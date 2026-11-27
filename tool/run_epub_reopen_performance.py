#!/usr/bin/env python3
"""隔离Release包：一次原生开书后，同PID返回书库并重复原生点击。"""
import argparse
import hashlib
import json
import pathlib
import subprocess
import time
import urllib.parse
import urllib.request

from run_epub_open_instrumentation import ADB, PACKAGE
from run_epub_open_ios_performance import BUNDLE
from epub_reopen_report_validation import validate_reopen_series
from epub_open_report_validation import validate_real_open_report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--platform', choices=['android', 'ios'], default='android')
    parser.add_argument('--apk', type=pathlib.Path)
    parser.add_argument('--app', type=pathlib.Path)
    parser.add_argument('--device', required=True)
    parser.add_argument('--output', required=True, type=pathlib.Path)
    parser.add_argument('--cycles', type=int, default=10)
    parser.add_argument('--sample', choices=['moby', 'local', 'windows', 'complex', 'images'], default='local')
    parser.add_argument('--run-name', default='20261125-local-reopen-01')
    parser.add_argument('--wda-url', default='http://127.0.0.1:18123')
    parser.add_argument('--report-url', default='http://127.0.0.1:18167')
    parser.add_argument('--skip-install', action='store_true')
    parser.add_argument('--expect-artifact', choices=['absent', 'present'], default='absent')
    args = parser.parse_args()
    assert 2 <= args.cycles <= 20
    assert (args.apk is not None and args.app is None) if args.platform == 'android' else (args.app is not None and args.apk is None)
    for address in [args.wda_url, args.report_url]:
        parsed = urllib.parse.urlsplit(address)
        assert parsed.scheme == 'http' and parsed.hostname in ['localhost', '127.0.0.1']
    args.output.mkdir(exist_ok=False, parents=True)
    port = session = process_id = None
    cleanup_errors = []
    transport_errors = []
    stale_reports = []
    actions = []
    environment = {'platform': args.platform, 'device': args.device,
                   'driverSha256': hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()}

    def adb(*parts):
        return subprocess.run([ADB, '-s', args.device, *parts], check=True,
                              capture_output=True, text=True, timeout=20).stdout

    def wda(route, body=None, method=None):
        request = urllib.request.Request(args.wda_url + route,
            data=None if body is None else json.dumps(body).encode(),
            headers={'Content-Type': 'application/json'}, method=method)
        with urllib.request.urlopen(request, timeout=20) as response:
            result = json.load(response)
        assert not (isinstance(result.get('value'), dict) and 'error' in result['value']), result
        return result

    def active():
        info = wda('/session/' + session + '/wda/activeAppInfo')['value']
        assert info['bundleId'] == BUNDLE and int(info['pid']) == process_id

    def tap(x, y):
        if args.platform == 'android':
            adb('shell', 'input', 'tap', str(x), str(y))
        else:
            wda('/session/' + session + '/actions', {'actions': [{
                'type': 'pointer', 'id': 'reopen-finger', 'parameters': {'pointerType': 'touch'},
                'actions': [{'type': 'pointerMove', 'duration': 0, 'x': x, 'y': y},
                            {'type': 'pointerDown', 'button': 0},
                            {'type': 'pause', 'duration': 100},
                            {'type': 'pointerUp', 'button': 0}]}]})

    try:
        if args.platform == 'android':
            command = ['python3', 'tool/run_epub_open_instrumentation.py',
                '--apk', str(args.apk), '--device', args.device, '--output', str(args.output / 'initial'),
                '--real-file', '--release-transport', '--physical-device', '--expect-artifact', args.expect_artifact,
                '--keep-app-open']
        else:
            command = ['python3', 'tool/run_epub_open_ios_performance.py',
                '--app', str(args.app), '--device', args.device, '--output', str(args.output / 'initial'),
                '--sample', args.sample, '--run-name', args.run_name, '--expect-artifact', args.expect_artifact,
                '--wda-url', args.wda_url, '--report-url', args.report_url, '--keep-app-open']
        if args.skip_install:
            command.append('--skip-install')
        initial = subprocess.run(command, capture_output=True, text=True)
        (args.output / 'initial.log').write_text(initial.stdout + initial.stderr)
        initial.check_returncode()
        reports = [json.loads((args.output / 'initial/report.json').read_text())]
        process_id = reports[0]['pid']
        assert reports[0]['sameProcessRepeat'] and reports[0]['expectedRepeatCount'] == args.cycles
        if args.platform == 'android':
            port = adb('forward', 'tcp:0', 'tcp:18767').strip()
            url = f'http://127.0.0.1:{port}'
            environment['thermalBefore'] = adb('shell', 'dumpsys', 'thermalservice')
        else:
            url = args.report_url
            created = wda('/session', {'capabilities': {'alwaysMatch': {
                'shouldWaitForQuiescence': False, 'waitForIdleTimeout': 0}}})
            session = created.get('sessionId') or created['value']['sessionId']
            active()
        for cycle in range(1, args.cycles + 1):
            folder = args.output / f'{cycle:02}'
            folder.mkdir()
            action = {'cycle': cycle, 'pid': process_id}
            actions.append(action)
            if args.platform == 'android':
                assert adb('shell', 'pidof', PACKAGE).strip() == str(process_id)
                action['returnInput'] = 'ADB KEYCODE_BACK'
                (args.output / 'actions.json').write_text(json.dumps(actions, indent=2))
                adb('shell', 'input', 'keyevent', 'KEYCODE_BACK')
            else:
                active()
                def close_elements():
                    return wda('/session/' + session + '/elements', {
                        'using': 'predicate string',
                        'value': 'type == "XCUIElementTypeButton" AND (label == "Close" OR label == "关闭")',
                    })['value']
                elements = close_elements()
                action['closeMatchesBeforeReveal'] = len(elements)
                if not elements:
                    # 正式阅读器默认隐藏工具栏，中央点击只显示工具栏；不重发关闭或封面手势。
                    size = wda('/session/' + session + '/window/size')['value']
                    action['revealToolbarTap'] = {'x': size['width'] / 2, 'y': size['height'] / 2}
                    (args.output / 'actions.json').write_text(json.dumps(actions, indent=2))
                    tap(action['revealToolbarTap']['x'], action['revealToolbarTap']['y'])
                    deadline = time.monotonic() + 6
                    while time.monotonic() < deadline:
                        elements = close_elements()
                        if elements:
                            break
                        time.sleep(.05)
                action['closeMatchesAfterReveal'] = len(elements)
                (args.output / 'actions.json').write_text(json.dumps(actions, indent=2))
                assert len(elements) == 1, 'Expected one native reader close button'
                element = elements[0].get('element-6066-11e4-a52e-4f735466cecf') or elements[0]['ELEMENT']
                route = '/session/' + session + '/element/' + element
                assert wda(route + '/displayed')['value'] is True
                assert wda(route + '/enabled')['value'] is True
                rect = wda(route + '/rect')['value']
                assert rect['width'] > 0 and rect['height'] > 0
                action.update(returnInput='WDA native close tap', closeRect=rect)
                (args.output / 'actions.json').write_text(json.dumps(actions, indent=2))
                tap(rect['x'] + rect['width'] / 2, rect['y'] + rect['height'] / 2)

            def read(name):
                try:
                    with urllib.request.urlopen(url + f'/repeat-{cycle}-{name}', timeout=1) as response:
                        value = json.load(response)
                    if value['pid'] != process_id:
                        observation = {'name': name, 'pid': value['pid'], 'cycleNumber': value['cycleNumber']}
                        if observation not in stale_reports:
                            stale_reports.append(observation)
                        return None
                    if value['cycleNumber'] != cycle:
                        (folder / 'unexpected-report-identity.json').write_text(json.dumps({
                            'expectedPid': process_id, 'expectedCycle': cycle,
                            'actualPid': value['pid'], 'actualCycle': value['cycleNumber'],
                            'name': name,
                        }, indent=2))
                        raise AssertionError('Current-process report has wrong cycle')
                    return value
                except (OSError, json.JSONDecodeError) as error:
                    transport_errors.append({'cycle': cycle, 'name': name, 'error': str(error)})
                    return None

            def wait(name):
                deadline = time.monotonic() + 30
                while time.monotonic() < deadline:
                    value = read(name)
                    if value is not None:
                        return value
                    # 准备失败可能先产出拒绝报告；保留它，不能只等ready到超时。
                    rejected = read('report.json') if name == 'ready.json' else None
                    if rejected and not rejected['measurementAccepted']:
                        (folder / 'report.json').write_text(json.dumps(rejected, indent=2))
                        raise AssertionError('Cycle preparation rejected: ' + str(rejected.get('probeError')))
                    time.sleep(.05)
                raise TimeoutError(f'No current-process cycle {cycle} {name}')

            ready = wait('ready.json')
            (folder / 'ready.json').write_text(json.dumps(ready, indent=2))
            ratio = ready['devicePixelRatio'] if args.platform == 'android' else 1
            action.update(tapX=round(ready['x'] * ratio), tapY=round(ready['y'] * ratio))
            (args.output / 'actions.json').write_text(json.dumps(actions, indent=2))
            if args.platform == 'ios':
                active()
            tap(action['tapX'], action['tapY'])
            report = wait('report.json')
            (folder / 'report.json').write_text(json.dumps(report, indent=2))
            # 第一轮也立即拒绝失败报告，避免继续返回把原始失败放大成连接超时。
            validate_real_open_report(report)
            if args.platform == 'ios':
                after = wait('environment-after.json')
                (folder / 'environment-after.json').write_text(json.dumps(after, indent=2))
                hashes = json.loads((args.output / 'initial/environment.json').read_text())['appSha256']
                for hardware in [report['iosHardwareBefore'], after['iosHardwareAfter']]:
                    assert hardware['appSha256'] == hashes
                    assert hardware['thermalState'] == 0 and not hardware['lowPowerMode']
                active()
            reports.append(report)
            if cycle >= 2:
                validate_reopen_series(reports)
            print(json.dumps({'cycle': cycle, 'pid': process_id, 'readableUs': report.get('openToReadableUs')}), flush=True)
        if args.platform == 'android':
            environment['thermalAfter'] = adb('shell', 'dumpsys', 'thermalservice')
        summary = validate_reopen_series(reports)
        summary['limitations'] = 'Descriptive same-process measurements, no approved same-process timing or RSS threshold. Includes probe/runtime allocations; RSS trend alone does not prove a leak.'
        (args.output / 'summary.json').write_text(json.dumps(summary, indent=2))
        print(json.dumps(summary), flush=True)
    finally:
        def cleanup(action):
            try:
                action()
            except (OSError, subprocess.SubprocessError, AssertionError) as error:
                cleanup_errors.append(str(error))
        if port:
            cleanup(lambda: adb('forward', '--remove', 'tcp:' + port))
        if args.platform == 'android':
            cleanup(lambda: adb('shell', 'am', 'force-stop', PACKAGE))
        elif process_id:
            cleanup(lambda: subprocess.run(['xcrun', 'devicectl', 'device', 'process', 'terminate',
                '--device', args.device, '--pid', str(process_id)], capture_output=True,
                text=True, check=True, timeout=20))
        if session:
            cleanup(lambda: wda('/session/' + session, method='DELETE'))
        environment.update(cleanupErrors=cleanup_errors, transportErrors=transport_errors,
                           staleReportObservations=stale_reports)
        (args.output / 'environment.json').write_text(json.dumps(environment, indent=2))


if __name__ == '__main__':
    main()
