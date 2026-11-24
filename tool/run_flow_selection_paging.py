#!/usr/bin/env python3
"""在独立模拟器包中验证手柄页边停留、松手停止及可见高亮菜单。"""
import argparse
import json
import plistlib
import re
import subprocess
import time
import urllib.request
from pathlib import Path

IOS_BUNDLE = 'com.github.vonhezhou.fbooks.flowConversionAcceptance'
ANDROID_PACKAGE = 'com.github.vonhezhou.fbooks.flow_conversion_acceptance'


def command(args, check=True):
    return subprocess.run(args, capture_output=True, text=True, check=check, timeout=40)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--platform', required=True, choices=['ios', 'android'])
    parser.add_argument('--device', required=True, help='仅接受专用模拟器')
    parser.add_argument('--app', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--legacy', action='store_true')
    parser.add_argument('--ltr', action='store_true')
    parser.add_argument('--wda-url', default='http://127.0.0.1:18124')
    parser.add_argument('--adb', default='adb')
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    root_name = 'selection-paging-{}-{}-20261124'.format(
        'ltr' if args.ltr else 'rtl', 'legacy' if args.legacy else 'semantic')
    adb = [args.adb, '-s', args.device]
    session = None
    ios_root = None
    app_pid = None
    actions = []

    def wda(path, body=None):
        payload = None if body is None else json.dumps(body).encode()
        req = urllib.request.Request(args.wda_url + path, data=payload,
                                     headers={'Content-Type': 'application/json'})
        with urllib.request.urlopen(req, timeout=30) as response:
            value = json.load(response)
        if isinstance(value.get('value'), dict) and 'error' in value['value']:
            raise RuntimeError(str(value))
        return value

    def read(name):
        if args.platform == 'android':
            result = command(adb + ['shell', 'run-as', ANDROID_PACKAGE, 'cat',
                                   'files/' + root_name + '/' + name], check=False)
            if result.returncode:
                return None
            raw = result.stdout
        else:
            path = ios_root / name
            if not path.exists():
                return None
            raw = path.read_text()
        try:
            value = json.loads(raw)
        except ValueError:
            return None
        return value if value.get('pid') == app_pid else None

    def wait(name):
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            report = read('report.json')
            if report is not None and report.get('passed') is False:
                (args.output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
                raise RuntimeError(report.get('error'))
            value = read(name)
            if value is not None:
                (args.output / name).write_text(json.dumps(value, indent=2) + '\n')
                return value
            time.sleep(.05)
        raise RuntimeError('No current protocol message: ' + name)

    def native_pointer(source, target=None, hold_ms=900):
        if args.platform == 'android':
            ratio = source['devicePixelRatio']
            start = [round(source[k] * ratio) for k in ['x', 'y']]
            if target is None:
                command(adb + ['shell', 'input', 'touchscreen', 'swipe', *map(str, start), *map(str, start), str(hold_ms)])
                actions.append({'source': source, 'target': None, 'holdMs': hold_ms, 'transport': 'adb-input-swipe'})
                (args.output / 'actions.json').write_text(json.dumps(actions, indent=2) + '\n')
                return
            command(adb + ['shell', 'input', 'motionevent', 'DOWN', *map(str, start)])
            finish = start
            if target is not None:
                finish = [round(target[k] * ratio) for k in ['x', 'y']]
                for step in range(1, 11):
                    point = [round(a + (b - a) * step / 10) for a, b in zip(start, finish)]
                    command(adb + ['shell', 'input', 'motionevent', 'MOVE', *map(str, point)])
                    time.sleep(.06)
            time.sleep(hold_ms / 1000)
            command(adb + ['shell', 'input', 'motionevent', 'UP', *map(str, finish)])
        else:
            pointer = [{'type': 'pointerMove', 'duration': 0, 'x': round(source['x']), 'y': round(source['y'])},
                       {'type': 'pointerDown', 'button': 0}]
            if target is not None:
                pointer.append({'type': 'pointerMove', 'duration': 600,
                                'x': round(target['x']), 'y': round(target['y'])})
            hold = target or source
            pointer.extend([{'type': 'pointerMove', 'duration': hold_ms, 'x': round(hold['x']), 'y': round(hold['y'])}, {'type': 'pointerUp', 'button': 0}])
            wda('/session/' + session + '/actions', {'actions': [
                {'type': 'pointer', 'id': 'paging-finger', 'parameters': {'pointerType': 'touch'}, 'actions': pointer}]})
        actions.append({'source': source, 'target': target, 'holdMs': hold_ms})
        (args.output / 'actions.json').write_text(json.dumps(actions, indent=2) + '\n')

    def highlight():
        if args.platform == 'android':
            from xml.etree import ElementTree
            dump = '/data/local/tmp/fbooks-paging-selection.xml'
            def tree():
                command(adb + ['shell', 'uiautomator', 'dump', dump])
                raw = command(adb + ['shell', 'cat', dump]).stdout
                (args.output / 'menu.xml').write_text(raw)
                return ElementTree.fromstring(raw)
            def find(value, labels):
                return [node for node in value.iter('node')
                        if node.get('text') in labels or node.get('content-desc') in labels]
            def tap(node):
                a, b, c, d = map(int, re.findall(r'\d+', node.attrib['bounds']))
                command(adb + ['shell', 'input', 'tap', str((a + c) // 2), str((b + d) // 2)])
            value = tree()
            buttons = find(value, ['Highlight', '高亮'])
            if not buttons:
                more = find(value, ['More options', '更多选项', 'More', '更多'])
                if more:
                    tap(more[0])
                    buttons = find(tree(), ['Highlight', '高亮'])
            if not buttons:
                raise RuntimeError('Visible Highlight menu not found')
            tap(buttons[0])
        else:
            def find(labels):
                expr = '//*[@type="XCUIElementTypeButton" and @visible="true" and (' + ' or '.join(
                    '@name="' + label + '"' for label in labels) + ')]'
                return wda('/session/' + session + '/elements', {'using': 'xpath', 'value': expr})['value']
            def tap(node):
                key = node.get('element-6066-11e4-a52e-4f735466cecf') or node['ELEMENT']
                wda('/session/' + session + '/element/' + key + '/click', {})
            buttons = find(['Highlight', '高亮'])
            if not buttons:
                more = find(['More', '更多', 'Show more items'])
                if more:
                    tap(more[0])
                    buttons = find(['Highlight', '高亮'])
            (args.output / 'menu.xml').write_text(wda('/session/' + session + '/source')['value'])
            if not buttons:
                raise RuntimeError('Visible Highlight menu not found')
            tap(buttons[0])

    try:
        if args.platform == 'ios':
            metadata = plistlib.loads((args.app / 'Info.plist').read_bytes())
            assert metadata['CFBundleIdentifier'] == IOS_BUNDLE
            assert 'iPhoneSimulator' in metadata['CFBundleSupportedPlatforms']
            command(['xcrun', 'simctl', 'install', args.device, str(args.app)])
            container = command(['xcrun', 'simctl', 'get_app_container', args.device, IOS_BUNDLE, 'data']).stdout.strip()
            ios_root = Path(container) / 'Library/Application Support' / root_name
            value = wda('/session', {'capabilities': {'alwaysMatch': {'shouldWaitForQuiescence': False}}})
            session = value.get('sessionId') or value['value']['sessionId']
            result = command(['xcrun', 'simctl', 'launch', '--terminate-running-process', args.device, IOS_BUNDLE])
            app_pid = int(re.findall(r': (\d+)', result.stdout)[-1])
        else:
            assert args.device.startswith('emulator-')
            assert command(adb + ['shell', 'getprop', 'ro.kernel.qemu']).stdout.strip() == '1'
            command(adb + ['install', '-r', str(args.app)])
            command(adb + ['shell', 'am', 'force-stop', ANDROID_PACKAGE])
            activity = command(adb + ['shell', 'cmd', 'package', 'resolve-activity', '--brief', ANDROID_PACKAGE]).stdout.strip().splitlines()[-1]
            assert activity.startswith(ANDROID_PACKAGE + '/')
            command(adb + ['shell', 'am', 'start', '-W', '-n', activity])
            app_pid = int(command(adb + ['shell', 'pidof', ANDROID_PACKAGE]).stdout.split()[0])
        print('Launched native paging probe', args.platform, app_pid, flush=True)
        select = wait('select-request.json')
        native_pointer(select)
        drag = wait('drag-request.json')
        source = dict(drag['handle'], devicePixelRatio=drag['devicePixelRatio'])
        native_pointer(source, drag, hold_ms=1300)
        wait('menu-request.json')
        highlight()
        report = wait('report.json')
        assert report['passed'] and report['rtl'] == (not args.ltr) and report['legacy'] == args.legacy
        assert report['fixedStartStayed'] and report['pageAtRelease'] >= 2
        assert report['pageAtRelease'] == report['pageAfterReleaseWait']
        assert report['initialSelection']['start'] == report['finalSelection']['start']
        assert report['finalSelection']['end'] > report['initialSelection']['end']
        assert len([p for p in report['pointerEvents'] if p['type'] == 'PointerDownEvent']) >= 3
        assert not report['frameworkErrors']
        print('Native paging, release stop and exact annotation PASS', flush=True)
    finally:
        if app_pid is not None:
            if args.platform == 'ios':
                command(['xcrun', 'simctl', 'terminate', args.device, IOS_BUNDLE], check=False)
            else:
                command(adb + ['shell', 'am', 'force-stop', ANDROID_PACKAGE], check=False)
                command(adb + ['shell', 'rm', '-f', '/data/local/tmp/fbooks-paging-selection.xml'], check=False)


if __name__ == '__main__':
    main()
