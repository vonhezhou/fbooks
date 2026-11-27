#!/usr/bin/env python3
"""物理Android/iPhone：真实封面点击后，原生翻页／滚动与逐帧预算验证。"""
import argparse
import json
import pathlib
import re
import subprocess
import time
import urllib.error
import urllib.request

from epub_reading_report_validation import validate_reading_report, reading_gesture_coordinates, validate_window_traversal, validate_complex_scene
from epub_open_report_validation import validate_sample_identity
from run_epub_open_instrumentation import ADB, PACKAGE
from run_epub_open_ios_performance import BUNDLE


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--platform', required=True, choices=['android', 'ios'])
    parser.add_argument('--device', required=True)
    parser.add_argument('--app', required=True, type=pathlib.Path)
    parser.add_argument('--sample', required=True, choices=['moby', 'local', 'windows', 'complex', 'images', 'images-paged'])
    parser.add_argument('--run-name', required=True)
    parser.add_argument('--mode', choices=['paged', 'scroll'], default='paged')
    parser.add_argument('--expected-gestures', type=int, choices=[30, 90], default=30)
    parser.add_argument('--require-window-traversal', action='store_true')
    parser.add_argument('--output', required=True, type=pathlib.Path)
    parser.add_argument('--expect-artifact', required=True, choices=['present', 'absent'])
    parser.add_argument('--skip-install', action='store_true')
    parser.add_argument('--prepare-only', action='store_true')
    parser.add_argument('--keep-app-open', action='store_true')
    parser.add_argument('--wda-url', default='http://127.0.0.1:18123')
    parser.add_argument('--report-url', default='http://127.0.0.1:18167')
    args = parser.parse_args()
    assert args.expected_gestures == 30 or (args.sample == 'images-paged' and args.mode == 'paged')
    assert not args.require_window_traversal or args.sample in ['windows', 'images-paged']
    assert re.fullmatch(r'[A-Za-z0-9-]+', args.run_name)
    args.output.mkdir(parents=True, exist_ok=False)
    port = session = process_id = None
    environment = {'platform': args.platform, 'device': args.device, 'mode': args.mode,
                   'expectedGestures': args.expected_gestures,
                   'requireWindowTraversal': args.require_window_traversal or args.sample == 'windows'}
    transport_errors = []
    succeeded = False

    def adb(*parts):
        return subprocess.run([ADB, '-s', args.device, *parts], capture_output=True,
                              text=True, check=True, timeout=20).stdout

    def wda(path, body=None, method=None):
        request = urllib.request.Request(args.wda_url + path,
            data=None if body is None else json.dumps(body).encode(),
            headers={'Content-Type': 'application/json'}, method=method)
        with urllib.request.urlopen(request, timeout=20) as response:
            result = json.load(response)
        assert not (isinstance(result.get('value'), dict) and 'error' in result['value']), result
        return result

    try:
        if args.platform == 'android':
            command = ['python3', 'tool/run_epub_open_instrumentation.py', '--apk', str(args.app),
                '--device', args.device, '--output', str(args.output / 'open'), '--real-file',
                '--release-transport', '--physical-device', '--keep-app-open',
                '--expect-artifact', args.expect_artifact]
        else:
            command = ['python3', 'tool/run_epub_open_ios_performance.py', '--app', str(args.app),
                '--device', args.device, '--sample', args.sample, '--run-name', args.run_name,
                '--output', str(args.output / 'open'), '--keep-app-open', '--report-url', args.report_url,
                '--wda-url', args.wda_url, '--expect-artifact', args.expect_artifact]
        if args.skip_install:
            command.append('--skip-install')
        opened = subprocess.run(command, capture_output=True, text=True, check=False)
        (args.output / 'open.log').write_text(opened.stdout + opened.stderr)
        opened.check_returncode()
        opening = json.loads((args.output / 'open' / 'report.json').read_text())
        process_id = opening['pid']
        assert opening['longChapter'] is True and opening['runDirectory'] == args.run_name
        validate_sample_identity(opening, args.sample)
        if args.platform == 'android':
            port = adb('forward', 'tcp:0', 'tcp:18767').strip()
            url = f'http://127.0.0.1:{port}'
            for name, service in [('thermalBefore', 'thermalservice'), ('batteryBefore', 'battery')]:
                environment[name] = adb('shell', 'dumpsys', service)
        else:
            url = args.report_url

        def read(name):
            try:
                with urllib.request.urlopen(url + '/' + name, timeout=1) as response:
                    value = json.load(response)
                if value.get('pid') == process_id and value.get('runDirectory') == args.run_name:
                    return value
            except urllib.error.HTTPError as error:
                if error.code != 404:
                    raise
            except (OSError, json.JSONDecodeError) as error:
                # 同一进程的报告传输可暂未就绪；只在既定等待窗口重读，不重发手势。
                transport_errors.append({'name': name, 'error': str(error)})
            return None

        def wait(name, seconds, predicate=lambda _: True):
            deadline = time.monotonic() + seconds
            while time.monotonic() < deadline:
                value = read(name)
                if value and predicate(value):
                    return value
                rejected = read('reading-report.json')
                if rejected and not rejected['measurementAccepted']:
                    (args.output / 'report.json').write_text(json.dumps(rejected, indent=2))
                    raise AssertionError('Reading probe rejected: ' + rejected['failure'])
                time.sleep(.05)
            raise TimeoutError('No current-process ' + name)

        ready = wait('reading-ready.json', 6)
        (args.output / 'ready.json').write_text(json.dumps(ready, indent=2))
        assert ready['buildMode'] == 'release' and ready['longChapter'] is True
        assert ready['publicationId'] == 'epub-open-' + args.sample
        assert ready['state']['mode'] == args.mode, 'Installed scene mode differs from requested mode'
        assert ready['expectedGestures'] == args.expected_gestures, 'Installed scene count differs from requested count'
        for path, method in [('/invalid', 'GET'), ('/reading-ready.json', 'POST')]:
            try:
                urllib.request.urlopen(urllib.request.Request(url + path, method=method), timeout=1)
                raise AssertionError('Report transport accepted an unsupported request')
            except urllib.error.HTTPError as error:
                assert error.code == 404
        if args.prepare_only:
            print(json.dumps({'preparedOnly': True, 'readingFramesCollected': False, 'pid': process_id}))
            succeeded = True
            return
        if args.platform == 'ios':
            created = wda('/session', {'capabilities': {'alwaysMatch': {
                'shouldWaitForQuiescence': False, 'waitForIdleTimeout': 0}}})
            session = created.get('sessionId') or created['value']['sessionId']
            active = wda('/session/' + session + '/wda/activeAppInfo')['value']
            assert active['bundleId'] == BUNDLE and int(active['pid']) == process_id
        state = ready['state']
        actions = []
        for number in range(1, args.expected_gestures + 1):
            x1, y1, x2, y2 = reading_gesture_coordinates(state)
            assert state['mode'] == ready['state']['mode']
            action = {'turn': number, 'startX': x1, 'endX': x2, 'startY': y1, 'endY': y2,
                      'durationMs': 350, 'attempted': True}
            actions.append(action)
            (args.output / 'actions.json').write_text(json.dumps(actions, indent=2))
            if args.platform == 'android':
                ratio = state['devicePixelRatio']
                adb('shell', 'input', 'swipe', str(round(x1 * ratio)), str(round(y1 * ratio)),
                    str(round(x2 * ratio)), str(round(y2 * ratio)), '350')
            else:
                wda('/session/' + session + '/actions', {'actions': [{
                    'type': 'pointer', 'id': 'reading-finger', 'parameters': {'pointerType': 'touch'},
                    'actions': [{'type': 'pointerMove', 'duration': 0, 'x': x1, 'y': y1},
                                {'type': 'pointerDown', 'button': 0},
                                {'type': 'pointerMove', 'duration': 350, 'x': x2, 'y': y2},
                                {'type': 'pointerUp', 'button': 0}]}]})
            observed = wait('reading-state.json', 6, lambda p: p['completedGestures'] == number)
            state = observed['state']
            action['observed'] = observed
            (args.output / 'actions.json').write_text(json.dumps(actions, indent=2))
        report = wait('reading-report.json', 8)
        (args.output / 'report.json').write_text(json.dumps(report, indent=2))
        target = validate_reading_report(report, ready, opening)
        if args.sample in ['complex', 'images', 'images-paged']:
            environment['complexScene'] = validate_complex_scene(report, ready)
        if args.sample == 'windows' or args.require_window_traversal:
            environment['windowTraversal'] = validate_window_traversal(report, ready)
        if args.platform == 'android':
            environment['thermalAfter'] = adb('shell', 'dumpsys', 'thermalservice')
            qualified = all(re.search(r'^Thermal Status: 0$', environment[k], re.M)
                            for k in ['thermalBefore', 'thermalAfter'])
        else:
            app_hashes = json.loads((args.output / 'open' / 'environment.json').read_text())['appSha256']
            for hardware in [report['hardwareBefore'], report['hardwareAfter']]:
                assert hardware['appSha256'] == app_hashes
            qualified = all(h['thermalState'] == 0 and not h['lowPowerMode']
                            for h in [report['hardwareBefore'], report['hardwareAfter']])
            active = wda('/session/' + session + '/wda/activeAppInfo')['value']
            assert active['bundleId'] == BUNDLE and int(active['pid']) == process_id
        environment['hardwareQualified'] = qualified
        environment['performanceTargetPassed'] = target if qualified else None
        succeeded = True
        print(json.dumps({'measurementAccepted': True, 'hardwareQualified': qualified,
                          'performanceTargetPassed': target if qualified else None,
                          'pid': process_id, 'report': str(args.output / 'report.json')}))
    finally:
        cleanup_errors = []
        def cleanup(action):
            try:
                action()
            except (OSError, subprocess.SubprocessError, AssertionError) as error:
                cleanup_errors.append(str(error))
        if process_id and (args.prepare_only or not (succeeded and args.keep_app_open)):
            if args.platform == 'android':
                cleanup(lambda: adb('shell', 'am', 'force-stop', PACKAGE))
            else:
                cleanup(lambda: subprocess.run(['xcrun', 'devicectl', 'device', 'process', 'terminate',
                    '--device', args.device, '--pid', str(process_id)], check=True,
                    capture_output=True, text=True, timeout=20))
        if session:
            cleanup(lambda: wda('/session/' + session, method='DELETE'))
        if port:
            cleanup(lambda: adb('forward', '--remove', f'tcp:{port}'))
        environment['cleanupErrors'] = cleanup_errors
        environment['transportErrors'] = transport_errors
        (args.output / 'environment.json').write_text(json.dumps(environment, indent=2))


if __name__ == '__main__':
    main()
