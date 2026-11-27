#!/usr/bin/env python3
"""隔离验收包的真实封面点击；默认模拟器，真机Release须显式指定。"""
import argparse
import atexit
import json
import pathlib
import re
import hashlib
import subprocess
import time
import urllib.error
import urllib.request

from epub_open_report_validation import validate_real_open_report

ADB = '/Users/von/Library/Android/sdk/platform-tools/adb'
PACKAGE = 'com.github.vonhezhou.fbooks.flow_conversion_acceptance'
ROOT = 'files/epub-open-instrument-20261125'


def is_locked(policy):
    return bool(re.search(r'^\s*(?:showing|mKeyguardShowing|isKeyguardShowing|KeyguardShowing)=true\b',
                          policy, re.MULTILINE))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--apk', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--expect-prewarm-rejection', action='store_true')
    parser.add_argument('--real-file', action='store_true')
    parser.add_argument('--release-transport', action='store_true')
    parser.add_argument('--diagnose-late-work', action='store_true')
    parser.add_argument('--expect-artifact', choices=['absent', 'present'])
    parser.add_argument('--device', default='emulator-5556')
    parser.add_argument('--physical-device', action='store_true')
    parser.add_argument('--skip-install', action='store_true')
    parser.add_argument('--inspect-only', action='store_true')
    parser.add_argument('--keep-app-open', action='store_true')
    args = parser.parse_args()
    output = pathlib.Path(args.output)
    output.mkdir(parents=True, exist_ok=False)
    succeeded = False
    pid = None

    def adb(*parts, check=True):
        return subprocess.run([ADB, '-s', args.device, *parts], text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=check, timeout=20)

    root = 'files/epub-open-moby-20261125-smoke' if args.real_file else ROOT

    port = None
    transport_errors = []

    def read(name):
        if port is not None:
            try:
                with urllib.request.urlopen(f'http://127.0.0.1:{port}/{name}', timeout=1) as response:
                    return json.load(response)
            except (OSError, json.JSONDecodeError) as error:
                transport_errors.append({'phase': name, 'error': type(error).__name__, 'detail': str(error)})
                (output / 'transport-errors.json').write_text(json.dumps(transport_errors, indent=2))
                return None
        result = adb('shell', 'run-as', PACKAGE, 'cat', f'{root}/{name}', check=False)
        try:
            return json.loads(result.stdout)
        except json.JSONDecodeError:
            return None

    qemu = adb('shell', 'getprop', 'ro.kernel.qemu').stdout.strip() == '1'
    assert qemu != args.physical_device, 'Device kind does not match explicit collection mode'
    if args.physical_device:
        assert args.real_file and args.release_transport, 'Physical collection requires real-file Release transport'
    environment = {'device': args.device, 'physicalDevice': not qemu,
        'apkSha256': hashlib.sha256(pathlib.Path(args.apk).read_bytes()).hexdigest()}
    for key in ['ro.product.model', 'ro.build.version.release', 'ro.build.version.sdk']:
        environment[key] = adb('shell', 'getprop', key).stdout.strip()
    for name, service in [('batteryBefore', 'battery'), ('thermalBefore', 'thermalservice'), ('displayBefore', 'display')]:
        environment[name] = adb('shell', 'dumpsys', service).stdout
    (output / 'environment.json').write_text(json.dumps(environment, indent=2))
    if args.physical_device and not args.inspect_only:
        policy = adb('shell', 'dumpsys', 'activity', 'activities').stdout
        (output / 'lock-before-launch.txt').write_text(policy)
        assert not is_locked(policy), 'Physical device is locked; no launch or tap injected'

    if args.skip_install:
        location = adb('shell', 'pm', 'path', PACKAGE).stdout.strip()
        assert location.startswith('package:/data/app/') and '\n' not in location, 'Expected one installed acceptance APK'
        installed_digest = adb('shell', 'sha256sum', location.removeprefix('package:')).stdout.split()[0]
        assert installed_digest == environment['apkSha256'], 'Installed acceptance APK differs; refusing to reuse it'
    else:
        adb('install', '-r', str(pathlib.Path(args.apk).resolve()))
    adb('shell', 'am', 'force-stop', PACKAGE)
    if args.physical_device and not args.inspect_only:
        adb('shell', 'input', 'keyevent', 'KEYCODE_WAKEUP')
    adb('shell', 'am', 'start', '-n', f'{PACKAGE}/.MainActivity')
    def cleanup():
        try:
            if not succeeded and pid:
                try:
                    log = adb('logcat', '-d', '--pid=' + pid, check=False)
                    (output / 'logcat.txt').write_text(log.stdout)
                except subprocess.TimeoutExpired as error:
                    (output / 'cleanup-logcat-error.txt').write_text(str(error))
        finally:
            if not (succeeded and args.keep_app_open):
                adb('shell', 'am', 'force-stop', PACKAGE, check=False)
    atexit.register(cleanup)
    if args.release_transport:
        assert args.real_file, 'HTTP report transport only supported by real-file entry'
        port = adb('forward', 'tcp:0', 'tcp:18767').stdout.strip()
        atexit.register(lambda: adb('forward', '--remove', f'tcp:{port}', check=False))
    deadline = time.monotonic() + 35
    pid = None
    ready = None
    while time.monotonic() < deadline:
        pid = adb('shell', 'pidof', PACKAGE, check=False).stdout.strip()
        ready = read('ready.json')
        if pid and ready and str(ready['pid']) == pid:
            break
        report = read('report.json')
        if pid and report and str(report['pid']) == pid:
            (output / 'report.json').write_text(json.dumps(report, indent=2))
            raise RuntimeError(f'Probe failed before ready: {report}')
        time.sleep(0.1)
    else:
        raise TimeoutError('No current-process library ready report')
    (output / 'ready.json').write_text(json.dumps(ready, indent=2))
    if port is not None:
        for route, method in [('/invalid', 'GET'), ('/ready.json', 'POST')]:
            request = urllib.request.Request(f'http://127.0.0.1:{port}{route}', method=method)
            try:
                urllib.request.urlopen(request, timeout=1)
                raise AssertionError('Report server accepted unsupported request')
            except urllib.error.HTTPError as error:
                assert error.code == 404

    if args.inspect_only:
        succeeded = True
        print(json.dumps({'inspectionOnly': True, 'cache': ready.get('cacheStateAtReport'), 'ready': str(output / 'ready.json')}))
        return
    if args.expect_artifact:
        assert bool(ready['conversionHeadsBeforeTap']) == (args.expect_artifact == 'present'), 'Cache group precondition failed; no tap injected'
    if args.physical_device:
        policy = adb('shell', 'dumpsys', 'window', 'policy').stdout
        assert not is_locked(policy), 'Physical device is locked; no tap injected'
        activities = adb('shell', 'dumpsys', 'activity', 'activities').stdout
        resumed = [line for line in activities.splitlines() if 'ResumedActivity' in line or 'topResumedActivity' in line]
        assert any(PACKAGE in line for line in resumed), 'Acceptance app is not foreground; no tap injected'
        assert ready['buildMode'] == 'release', 'Physical baseline requires Release build'
    ratio = ready['devicePixelRatio']
    adb('shell', 'input', 'tap', str(round(ready['x'] * ratio)), str(round(ready['y'] * ratio)))
    # 开书从实际点击开始单独给30秒应用截止＋报告传输余量，启动耗时不挤占它。
    deadline = time.monotonic() + 35
    report = None
    while time.monotonic() < deadline:
        report = read('report.json')
        if report and str(report['pid']) == pid:
            break
        time.sleep(0.1)
    else:
        raise TimeoutError('No current-process completed measurement report')
    (output / 'report.json').write_text(json.dumps(report, indent=2))
    if args.diagnose_late_work and report.get('probeError'):
        diagnostic_deadline = time.monotonic() + 95
        while time.monotonic() < diagnostic_deadline:
            diagnostic = read('diagnostic.json')
            if diagnostic and str(diagnostic['pid']) == pid:
                (output / 'diagnostic.json').write_text(json.dumps(diagnostic, indent=2))
                break
            time.sleep(0.5)
        else:
            raise TimeoutError('Late-stage diagnostic unavailable; original failure preserved')
    assert report['instrumentationOnly'] == (not args.real_file) and not report['eligibleForHardwareBaseline']
    assert not report.get('probeError'), f"Probe failed: {report.get('probeError')}; report={output / 'report.json'}"
    assert not report['frameworkErrors'], report['frameworkErrors']
    assert not report.get('providerFailures'), report.get('providerFailures')
    assert len(report['events']) == 2 and report['events'][0]['pointer'] == report['events'][1]['pointer'], report
    if args.real_file:
        validate_real_open_report(report)
    elif args.expect_prewarm_rejection:
        assert report['prewarmControl'] and not report['measurementAccepted'], report
        assert 'prewarmedReader' in report['completionError'], report
    else:
        assert not report['prewarmControl'] and report['measurementAccepted'], report
        assert report['readerWorkStarts'] == 1 and report['tap']['readerWorkStartsSinceArm'] == 0, report
    if port is not None:
        adb('forward', '--remove', f'tcp:{port}')
    environment['batteryAfter'] = adb('shell', 'dumpsys', 'battery').stdout
    environment['thermalAfter'] = adb('shell', 'dumpsys', 'thermalservice').stdout
    (output / 'environment.json').write_text(json.dumps(environment, indent=2))
    succeeded = True
    print(json.dumps({'passed': True, 'pid': pid, 'instrumentationOnly': not args.real_file, 'report': str(output / 'report.json')}))


if __name__ == '__main__':
    main()
