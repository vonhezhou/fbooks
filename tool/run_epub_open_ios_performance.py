#!/usr/bin/env python3
"""iPhone 专用 Release 包：devicectl 只读报告＋WDA 原生封面点击。"""
import argparse
import hashlib
import json
import pathlib
import plistlib
import re
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request

from epub_open_report_validation import validate_real_open_report, validate_sample_identity

BUNDLE = 'com.github.vonhezhou.fbooks.flowConversionAcceptance'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', required=True)
    parser.add_argument('--app', required=True, type=pathlib.Path)
    parser.add_argument('--output', required=True, type=pathlib.Path)
    parser.add_argument('--sample', required=True, choices=['moby', 'children', 'local', 'windows', 'complex', 'images', 'images-paged'])
    parser.add_argument('--run-name', required=True)
    parser.add_argument('--wda-url', default='http://127.0.0.1:18123')
    parser.add_argument('--expect-artifact', required=True, choices=['present', 'absent'])
    parser.add_argument('--keep-app-open', action='store_true')
    parser.add_argument('--skip-install', action='store_true')
    parser.add_argument('--report-url', help='指定 iPhone USB 转发的本机只读报告端口')
    parser.add_argument('--fresh-directory', action='store_true')
    args = parser.parse_args()
    assert re.fullmatch(r'[A-Za-z0-9-]+', args.run_name)
    if args.report_url:
        url = urllib.parse.urlsplit(args.report_url)
        assert url.scheme == 'http' and url.hostname in ['127.0.0.1', 'localhost']
    assert not args.fresh_directory or args.report_url, 'Fresh roots require USB report transport'
    args.output.mkdir(parents=True, exist_ok=False)
    info = plistlib.loads((args.app / 'Info.plist').read_bytes())
    assert info['CFBundleIdentifier'] == BUNDLE
    assert info['CFBundleSupportedPlatforms'] == ['iPhoneOS'], 'Physical build required'
    app_hashes = {name: hashlib.sha256((args.app / name).read_bytes()).hexdigest()
                  for name in ['Runner', 'Frameworks/App.framework/App', '_CodeSignature/CodeResources']}
    environment = {'device': args.device, 'appSha256': app_hashes,
                   'reportTransport': args.report_url or 'devicectl-copy'}
    transport_errors = []
    pid = None
    session = None
    succeeded = False

    def save_environment():
        (args.output / 'environment.json').write_text(json.dumps(environment, indent=2))

    def device(*parts, check=True):
        # launch 的 bundle 之后是应用参数，设备选项必须放在它前面。
        command = ['xcrun', 'devicectl', 'device', *parts[:2],
                   '--device', args.device, *parts[2:]]
        result = subprocess.run(command, capture_output=True,
                                text=True, check=False, timeout=25)
        if check and result.returncode:
            (args.output / 'command-failure.json').write_text(json.dumps({
                'command': command, 'stdout': result.stdout, 'stderr': result.stderr}, indent=2))
            result.check_returncode()
        return result

    def snapshot(kind, name):
        dest = args.output / (name + '.json')
        device('info', kind, '--json-output', str(dest))
        return json.loads(dest.read_text())['result']

    def wda(route, body=None, method=None):
        request = urllib.request.Request(args.wda_url + route,
            data=None if body is None else json.dumps(body).encode(),
            headers={'Content-Type': 'application/json'}, method=method)
        with urllib.request.urlopen(request, timeout=20) as response:
            result = json.load(response)
        value = result.get('value')
        assert not isinstance(value, dict) or 'error' not in value, result
        return result

    def read(name):
        if args.report_url:
            try:
                with urllib.request.urlopen(args.report_url + '/' + name, timeout=1) as response:
                    return json.load(response)
            except (OSError, json.JSONDecodeError) as error:
                transport_errors.append({'name': name, 'error': str(error)})
                (args.output / 'transport-errors.json').write_text(json.dumps(transport_errors, indent=2))
                return None
        dest = args.output / ('transport-' + name)
        relative = f'Library/Application Support/epub-open-{args.sample}-{args.run_name}/{name}'
        result = device('copy', 'from', '--domain-type', 'appDataContainer',
                        '--domain-identifier', BUNDLE, '--source', relative,
                        '--destination', str(dest), check=False)
        if result.returncode:
            transport_errors.append({'name': name, 'stderr': result.stderr})
            (args.output / 'transport-errors.json').write_text(json.dumps(transport_errors, indent=2))
            return None
        return json.loads(dest.read_text())

    def wait_report(name, seconds):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            value = read(name)
            if value and value['pid'] == pid:
                return value
            time.sleep(0.2)
        raise TimeoutError('No current-process ' + name)

    try:
        details = snapshot('details', 'device-before')
        assert details['hardwareProperties']['reality'] == 'physical'
        assert details['hardwareProperties']['platform'] == 'iOS'
        assert snapshot('lockState', 'lock-before')['passcodeRequired'] is False, 'iPhone locked; no tap injected'
        subprocess.run(['codesign', '--verify', '--strict', str(args.app)], check=True,
                       capture_output=True, text=True, timeout=20)
        if not args.skip_install:
            device('install', 'app', str(args.app))
        created = wda('/session', {'capabilities': {'alwaysMatch': {
            'shouldWaitForQuiescence': False, 'waitForIdleTimeout': 0}}})
        session = created.get('sessionId') or created['value']['sessionId']
        launch = args.output / 'launch.json'
        device('process', 'launch', '--terminate-existing', '--json-output', str(launch), BUNDLE)
        pid = json.loads(launch.read_text())['result']['process']['processIdentifier']
        ready = wait_report('ready.json', 35)
        (args.output / 'ready.json').write_text(json.dumps(ready, indent=2))
        validate_sample_identity(ready, args.sample)
        assert ready['buildMode'] == 'release'
        assert bool(ready.get('freshDirectory')) == args.fresh_directory
        if args.fresh_directory:
            assert ready['runDirectory'].startswith(f'{args.run_name}-{pid}-')
        else:
            assert ready['runDirectory'] == args.run_name
        assert ready['sourceLocationMatchesPublication'], 'Acceptance source path changed; no tap injected'
        assert ready['iosHardwareBefore']['appSha256'] == app_hashes, 'Installed app bytes differ; no tap injected'
        assert bool(ready['conversionHeadsBeforeTap']) == (args.expect_artifact == 'present')
        if args.report_url:
            for path, method in [('/invalid', 'GET'), ('/ready.json', 'POST')]:
                request = urllib.request.Request(args.report_url + path, method=method)
                try:
                    urllib.request.urlopen(request, timeout=1)
                    raise AssertionError('Report transport accepted an unsupported request')
                except urllib.error.HTTPError as error:
                    assert error.code == 404
        assert snapshot('lockState', 'lock-before-tap')['passcodeRequired'] is False
        active = wda('/session/' + session + '/wda/activeAppInfo')['value']
        assert active['bundleId'] == BUNDLE and int(active['pid']) == pid, active
        environment['foregroundBeforeTap'] = active
        actions = [{'type': 'pointer', 'id': 'cover', 'parameters': {'pointerType': 'touch'},
            'actions': [{'type': 'pointerMove', 'duration': 0, 'x': ready['x'], 'y': ready['y']},
                        {'type': 'pointerDown', 'button': 0},
                        {'type': 'pointerMove', 'duration': 50, 'x': ready['x'], 'y': ready['y']},
                        {'type': 'pointerUp', 'button': 0}]}]
        (args.output / 'actions.json').write_text(json.dumps(actions, indent=2))
        wda('/session/' + session + '/actions', {'actions': actions})
        report = wait_report('report.json', 35)
        (args.output / 'report.json').write_text(json.dumps(report, indent=2))
        validate_real_open_report(report)
        assert report['buildMode'] == 'release'
        assert report['sampleSha256'] == ready['sampleSha256']
        assert ready['iosHardwareBefore'] is not None
        after = wait_report('environment-after.json', 10)
        (args.output / 'environment-after.json').write_text(json.dumps(after, indent=2))
        assert after['iosHardwareAfter'] is not None
        environment['foregroundAfter'] = wda('/session/' + session + '/wda/activeAppInfo')['value']
        assert environment['foregroundAfter']['bundleId'] == BUNDLE
        assert int(environment['foregroundAfter']['pid']) == pid
        snapshot('lockState', 'lock-after')
        snapshot('details', 'device-after')
        succeeded = True
        print(json.dumps({'passed': True, 'pid': pid, 'report': str(args.output / 'report.json')}))
    finally:
        save_environment()
        if pid and not (succeeded and args.keep_app_open):
            device('process', 'terminate', '--pid', str(pid), check=False)
        if session:
            wda('/session/' + session, method='DELETE')


if __name__ == '__main__':
    main()
