#!/usr/bin/env python3
"""在独立验收包中注入模拟器原生滑动，核对实际位移和新进程位置恢复。"""

import argparse
import hashlib
import json
import plistlib
import re
import subprocess
import time
import urllib.request
import uuid
from pathlib import Path

IOS_BUNDLE = 'com.github.vonhezhou.fbooks.flowConversionAcceptance'
ANDROID_PACKAGE = 'com.github.vonhezhou.fbooks.flow_conversion_acceptance'


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def command(args, check=True, **kwargs):
    return subprocess.run(args, check=check, capture_output=True, text=True,
                          timeout=40, **kwargs)


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True,
                                    ensure_ascii=False).encode()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--platform', required=True, choices=['ios', 'android'])
    parser.add_argument('--device', required=True, help='仅接受已启动的模拟器')
    parser.add_argument('--app', required=True, type=Path)
    parser.add_argument('--sample', required=True, type=Path)
    parser.add_argument('--source-sha256', required=True)
    parser.add_argument('--run-name', required=True, help='须与包内 FBOOKS_LOCAL_PROBE_RUN 一致')
    parser.add_argument('--output', required=True, type=Path, help='新的本机证据目录')
    parser.add_argument('--adb', default=str(Path.home() / 'Library/Android/sdk/platform-tools/adb'))
    parser.add_argument('--wda-url', default='http://127.0.0.1:18124')
    args = parser.parse_args()
    require(re.fullmatch(r'[A-Za-z0-9-]+', args.run_name), 'Invalid run name')
    require(re.fullmatch(r'[a-f0-9]{64}', args.source_sha256), 'Invalid source digest')
    source = args.sample.read_bytes()
    require(hashlib.sha256(source).hexdigest() == args.source_sha256, 'Source digest mismatch')
    root = f'epub-local-{args.source_sha256[:12]}-{args.run_name}'
    args.output.mkdir(parents=True, exist_ok=False)
    adb = [args.adb, '-s', args.device]
    container = None
    session = None
    active = False
    reports = []
    actions = []

    def owned(*parts, check=True):
        return command(adb + ['shell', 'run-as', ANDROID_PACKAGE, *parts], check=check)

    def wda(path, body=None, method=None):
        request = urllib.request.Request(
            args.wda_url + path,
            data=None if body is None else json.dumps(body).encode(),
            headers={'Content-Type': 'application/json'}, method=method)
        with urllib.request.urlopen(request, timeout=20) as response:
            result = json.load(response)
        require(not isinstance(result.get('value'), dict) or
                'error' not in result['value'], 'WDA command failed')
        return result

    def read(name):
        if args.platform == 'ios':
            file = container / name
            return file.read_text() if file.exists() else None
        result = owned('cat', 'files/' + root + '/' + name, check=False)
        return result.stdout if result.returncode == 0 else None

    def write(name, value):
        if args.platform == 'ios':
            (container / name).write_text(value)
        else:
            subprocess.run(adb + ['exec-in', 'run-as', ANDROID_PACKAGE, 'tee',
                                  'files/' + root + '/' + name], input=value.encode(),
                           stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                           check=True, timeout=20)

    try:
        if args.platform == 'ios':
            devices = json.loads(command(['xcrun', 'simctl', 'list', 'devices', '-j']).stdout)
            selected = next((d for group in devices['devices'].values() for d in group
                             if d['udid'] == args.device and d['state'] == 'Booted'), None)
            require(selected, 'An already booted iOS Simulator is required')
            status = wda('/status')['value']
            require(status.get('ios', {}).get('simulatorVersion'), 'Simulator WDA required')
            require(wda('/wda/device/info')['value']['name'] == selected['name'],
                    'WDA is attached to another simulator')
            info = plistlib.loads((args.app / 'Info.plist').read_bytes())
            require(info['CFBundleIdentifier'] == IOS_BUNDLE, 'Independent bundle required')
            require('iPhoneSimulator' in info['CFBundleSupportedPlatforms'], 'Simulator app required')
            command(['xcrun', 'simctl', 'install', args.device, str(args.app)])
            base = Path(command(['xcrun', 'simctl', 'get_app_container', args.device,
                                 IOS_BUNDLE, 'data']).stdout.strip())
            container = base / 'Library/Application Support' / root
            container.mkdir(parents=True, exist_ok=False)
            (container / 'local.epub').write_bytes(source)
            # 不指定 bundle，建立触摸会话时不提前启动／重启被测应用。
            result = wda('/session', {'capabilities': {'alwaysMatch': {
                'shouldWaitForQuiescence': False, 'waitForIdleTimeout': 0,
                'disableAutomaticScreenshots': True}}})
            session = result.get('sessionId') or result['value']['sessionId']
        else:
            require(re.fullmatch(r'emulator-\d+', args.device), 'Android emulator required')
            require(command(adb + ['shell', 'getprop', 'ro.kernel.qemu']).stdout.strip() == '1',
                    'Refusing a physical Android device')
            sdk = Path(args.adb).parent.parent
            aapts = sorted((sdk / 'build-tools').glob('*/aapt'), reverse=True)
            require(aapts, 'Android build-tools aapt required')
            badging = command([str(aapts[0]), 'dump', 'badging', str(args.app)]).stdout
            require(re.search(r"^package: name='" + re.escape(ANDROID_PACKAGE) + "'", badging),
                    'Independent package required')
            command(adb + ['install', '-r', str(args.app)])
            require(owned('test', '-e', 'files/' + root, check=False).returncode != 0,
                    'Existing fixture preserved; choose a new run name and rebuild')
            owned('mkdir', '-p', 'files/' + root)
            # exec-in 不适合大文件加 tee 回显，改用独立暂存和应用身份复制。
            staging = '/data/local/tmp/fbooks-native-' + uuid.uuid4().hex + '.epub'
            try:
                command(adb + ['push', str(args.sample), staging])
                command(adb + ['shell', 'chmod', '644', staging])
                owned('cp', staging, 'files/' + root + '/local.epub')
                copied = owned('sha256sum', 'files/' + root + '/local.epub').stdout.split()[0]
                require(copied == args.source_sha256, 'Copied source digest mismatch')
            finally:
                command(adb + ['shell', 'rm', '-f', staging], check=False)
            activity = command(adb + ['shell', 'cmd', 'package', 'resolve-activity',
                                      '--brief', ANDROID_PACKAGE]).stdout.strip().splitlines()[-1]
            require(activity.startswith(ANDROID_PACKAGE + '/'), 'Unexpected launch activity')

        for label in ['first', 'reopen']:
            if args.platform == 'ios':
                result = command(['xcrun', 'simctl', 'launch', '--terminate-running-process',
                                  args.device, IOS_BUNDLE])
                pid = int(re.findall(r': (\d+)', result.stdout)[-1])
            else:
                command(adb + ['shell', 'am', 'force-stop', ANDROID_PACKAGE])
                command(adb + ['shell', 'am', 'start', '-W', '-n', activity])
                pid = int(command(adb + ['shell', 'pidof', ANDROID_PACKAGE]).stdout.split()[0])
            active = True
            print(f'{args.platform} {label}: started process {pid}', flush=True)
            deadline = time.monotonic() + 100
            acted = False
            while time.monotonic() < deadline:
                value = read('report-' + label + '.json')
                report = json.loads(value) if value else None
                if report and report['pid'] == pid:
                    (args.output / ('report-' + label + '.json')).write_text(value)
                    if not report.get('passed'):
                        failure = read('failure.txt')
                        if failure:
                            (args.output / 'failure.txt').write_text(failure)
                        raise RuntimeError('Probe failed; see local report and failure artifacts')
                    require(report['cold'] == (label == 'first'), 'Unexpected cache state')
                    require(report['sourceDigest'] == args.source_sha256, 'Wrong source')
                    require(report['scrollTransport'] == 'native-touch', 'Native mode required')
                    require(report['chapterIndexIsLightweight'], 'Full-body index detected')
                    if report.get('chapterWindowCount'):
                        require(report['renderedWindowEnd'] - report['renderedWindowStart'] ==
                                report['renderedChapterCharacters'] < report['largestChapterCharacters'],
                                'Invalid bounded window projection')
                    else:
                        require(report['renderedChapterCharacters'] == report['largestChapterCharacters'],
                                'Longest chapter incomplete')
                    require(not report['frameworkErrors'] and report['compatibilityReason'] is None,
                            'Framework error or compatibility fallback')
                    if label == 'first':
                        require(acted and ((report.get('windowBoundaryCrossed') is True and
                                           report.get('nativeCanonicalDelta', 0) > 0) or
                                          report['nativeScrollDelta'] > 100), 'No actual native scroll')
                    reports.append(report)
                    print(f'{args.platform} {label}: passed', flush=True)
                    break
                if label == 'first' and not acted:
                    value = read('touch-request.json')
                    request = json.loads(value) if value else None
                    if request and request['pid'] == pid:
                        if args.platform == 'ios':
                            foreground = wda('/session/' + session + '/wda/activeAppInfo')['value']
                            require(foreground['bundleId'] == IOS_BUNDLE and foreground['pid'] == pid,
                                    'WDA foreground does not match the launched simulator process')
                        scale = request['devicePixelRatio'] if args.platform == 'android' else 1
                        x, y1, y2 = [round(request[k] * scale) for k in ['x', 'fromY', 'toY']]
                        for _ in range(3):
                            if args.platform == 'android':
                                command(adb + ['shell', 'input', 'swipe', str(x), str(y1),
                                               str(x), str(y2), '500'])
                            else:
                                wda('/session/' + session + '/actions', {'actions': [{
                                    'type': 'pointer', 'id': 'reading-finger',
                                    'parameters': {'pointerType': 'touch'}, 'actions': [
                                        {'type': 'pointerMove', 'duration': 0, 'x': x, 'y': y1},
                                        {'type': 'pointerDown', 'button': 0},
                                        {'type': 'pointerMove', 'duration': 500, 'x': x, 'y': y2},
                                        {'type': 'pointerUp', 'button': 0}]}]})
                        actions.append({'pid': pid, 'count': 3, 'x': x, 'fromY': y1, 'toY': y2,
                                        'transport': 'adb-input-swipe' if args.platform == 'android'
                                        else 'wda-xctest-native-touch'})
                        write('touch-done', str(pid))
                        acted = True
                time.sleep(.1)
            else:
                raise RuntimeError('No final report before unchanged host deadline')

        first, reopened = reports
        require(first['pid'] != reopened['pid'], 'Fresh OS process required')
        require(first['savedLocator'] == reopened['persistedLocatorAtEntry'] ==
                reopened['rendererInitialLocator'], 'Exact persisted locator recovery failed')
        require(hashlib.sha256(args.sample.read_bytes()).hexdigest() == args.source_sha256,
                'Original sample changed')
        summary = {'passed': True, 'platform': args.platform, 'surface': 'simulator',
                   'driverSourceSha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
                   'sourceDigest': args.source_sha256, 'sourceBytes': len(source),
                   'nativeInput': actions, 'screenshotsCaptured': False,
                   'manualInteractionRequired': False, 'sourceUnchanged': True,
                   'runs': [{**{k: r[k] for k in [
                       'pid', 'buildMode', 'cold', 'prepareMs', 'chapters', 'canonicalCharacters',
                       'renderedChapterCharacters', 'chapterIndexIsLightweight', 'compatibilityReason',
                       'frameworkErrors', 'passed']},
                       **{k + 'Sha256': digest(r[k]) for k in [
                           'persistedLocatorAtEntry', 'rendererInitialLocator', 'savedLocator']}}
                            for r in reports],
                   'nativeScrollDelta': first['nativeScrollDelta'],
                   'nativeCanonicalDelta': first.get('nativeCanonicalDelta'),
                   'windowBoundaryCrossed': first.get('windowBoundaryCrossed'),
                   'limits': 'Simulator native input injection and fresh-process position contract. '
                             'Not a physical finger, hardware performance, or visual acceptance.'}
        (args.output / 'host-actions.json').write_text(json.dumps(actions, indent=2) + '\n')
        (args.output / 'summary.json').write_text(json.dumps(summary, indent=2) + '\n')
        print('Native simulator input and exact new-process recovery passed.', flush=True)
    finally:
        # 保留数据与失败夹具，只终止本次被测进程；不关闭用户的其他应用或模拟器。
        if active:
            if args.platform == 'ios':
                command(['xcrun', 'simctl', 'terminate', args.device, IOS_BUNDLE], check=False)
            else:
                command(adb + ['shell', 'am', 'force-stop', ANDROID_PACKAGE], check=False)
        if session:
            wda('/session/' + session, method='DELETE')


if __name__ == '__main__':
    main()
