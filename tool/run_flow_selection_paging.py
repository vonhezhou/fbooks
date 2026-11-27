#!/usr/bin/env python3
"""在独立模拟器中验证分页拖选或全章长端点，以及可见高亮菜单。"""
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
    parser.add_argument('--cross-chapter', action='store_true', help='单条跨章批注与真实来源范围')
    parser.add_argument('--windowed', action='store_true')
    parser.add_argument('--scroll', action='store_true')
    parser.add_argument('--body', action='store_true', help='同一指针长按后继续拖选')
    parser.add_argument('--mixed', action='store_true', help='交替 RTL/LTR 段落与阿拉伯／拉丁／数字混排')
    parser.add_argument('--spread', action='store_true', help='双页分页中的共享选区与整组翻页')
    parser.add_argument('--start-handle', action='store_true', help='从章中部向前拖独立起始手柄')
    parser.add_argument('--whole', action='store_true', help='语义滚动：全选完整长章后调整结束手柄')
    parser.add_argument('--legacy', action='store_true')
    parser.add_argument('--ltr', action='store_true')
    parser.add_argument('--wda-url', default='http://127.0.0.1:18124')
    parser.add_argument('--adb', default='adb')
    args = parser.parse_args()
    if args.scroll and not (args.windowed or args.cross_chapter):
        parser.error('--scroll requires --windowed')
    if args.body and not (args.windowed or args.cross_chapter):
        parser.error('--body requires --windowed')
    if args.windowed and (args.whole or args.legacy):
        parser.error('--windowed excludes --whole and --legacy')
    if args.start_handle and (not (args.windowed or args.cross_chapter) or args.body or args.whole or args.legacy):
        parser.error('--start-handle requires --windowed and excludes --body/--whole/--legacy')
    if args.whole and args.legacy:
        parser.error('--whole does not support --legacy')
    if args.spread and (not (args.windowed or args.cross_chapter) or args.scroll or args.whole or args.legacy):
        parser.error('--spread requires --windowed paging and excludes --scroll/--whole/--legacy')
    if args.mixed and (not (args.windowed or args.cross_chapter) or args.whole or args.legacy):
        parser.error('--mixed requires semantic --windowed chapter')
    if args.cross_chapter and any([args.windowed, args.whole, args.legacy]):
        parser.error('--cross-chapter excludes other selection protocols')
    args.output.mkdir(parents=True, exist_ok=True)
    if args.whole:
        protocol = 'whole'
    elif args.windowed:
        protocol = 'window-body' if args.body else 'window-start' if args.start_handle else 'window'
        protocol += '-scroll' if args.scroll else '-paging'
    else:
        protocol = 'paging'
    if args.spread:
        protocol += '-spread'
    if args.mixed:
        protocol += '-mixed'
    root_name = 'selection-{}-{}-{}-20261124'.format(
        protocol, 'ltr' if args.ltr else 'rtl', 'legacy' if args.legacy else 'semantic')
    if args.cross_chapter:
        root_name = 'selection-cross' + ('-body' if args.body else '') + ('-scroll' if args.scroll else '') + ('-start' if args.start_handle else '') + ('-rtl' if not args.ltr else '') + ('-spread' if args.spread else '') + ('-mixed' if args.mixed else '') + '-20261125'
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

    def native_pointer(source, target=None, hold_ms=900, start_hold_ms=0):
        if args.platform == 'android':
            ratio = source['devicePixelRatio']
            start = [round(source[k] * ratio) for k in ['x', 'y']]
            if target is None:
                command(adb + ['shell', 'input', 'touchscreen', 'swipe', *map(str, start), *map(str, start), str(hold_ms)])
                actions.append({'source': source, 'target': None, 'holdMs': hold_ms, 'transport': 'adb-input-swipe'})
                (args.output / 'actions.json').write_text(json.dumps(actions, indent=2) + '\n')
                return
            command(adb + ['shell', 'input', 'motionevent', 'DOWN', *map(str, start)])
            if start_hold_ms:
                time.sleep(start_hold_ms / 1000)
            finish = start
            if target is not None:
                finish = [round(target[k] * ratio) for k in ['x', 'y']]
                for step in range(1, 19 if args.whole else 11):
                    steps = 18 if args.whole else 10
                    point = [round(a + (b - a) * step / steps) for a, b in zip(start, finish)]
                    command(adb + ['shell', 'input', 'motionevent', 'MOVE', *map(str, point)])
                    time.sleep(.06)
            time.sleep(hold_ms / 1000)
            command(adb + ['shell', 'input', 'motionevent', 'UP', *map(str, finish)])
        else:
            pointer = [{'type': 'pointerMove', 'duration': 0, 'x': round(source['x']), 'y': round(source['y'])},
                       {'type': 'pointerDown', 'button': 0}]
            if start_hold_ms:
                pointer.append({'type': 'pointerMove', 'duration': start_hold_ms,
                                'x': round(source['x']), 'y': round(source['y'])})
            if target is not None:
                pointer.append({'type': 'pointerMove', 'duration': 600,
                                'x': round(target['x']), 'y': round(target['y'])})
            hold = target or source
            pointer.extend([{'type': 'pointerMove', 'duration': hold_ms, 'x': round(hold['x']), 'y': round(hold['y'])}, {'type': 'pointerUp', 'button': 0}])
            wda('/session/' + session + '/actions', {'actions': [
                {'type': 'pointer', 'id': 'paging-finger', 'parameters': {'pointerType': 'touch'}, 'actions': pointer}]})
        actions.append({'source': source, 'target': target, 'holdMs': hold_ms, 'startHoldMs': start_hold_ms})
        (args.output / 'actions.json').write_text(json.dumps(actions, indent=2) + '\n')

    def menu_action(labels):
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
            buttons = find(value, labels)
            if not buttons:
                more = find(value, ['More options', '更多选项', 'More', '更多'])
                if more:
                    tap(more[0])
                    buttons = find(tree(), labels)
            if not buttons:
                raise RuntimeError('Visible menu not found: ' + str(labels))
            tap(buttons[0])
        else:
            def find(labels):
                expr = '//*[@type="XCUIElementTypeButton" and @visible="true" and (' + ' or '.join(
                    '@name="' + label + '"' for label in labels) + ')]'
                return wda('/session/' + session + '/elements', {'using': 'xpath', 'value': expr})['value']
            def tap(node):
                key = node.get('element-6066-11e4-a52e-4f735466cecf') or node['ELEMENT']
                wda('/session/' + session + '/element/' + key + '/click', {})
            buttons = find(labels)
            if not buttons:
                more = find(['More', '更多', 'Show more items'])
                if more:
                    tap(more[0])
                    buttons = find(labels)
            (args.output / 'menu.xml').write_text(wda('/session/' + session + '/source')['value'])
            if not buttons:
                raise RuntimeError('Visible menu not found: ' + str(labels))
            tap(buttons[0])

    try:
        if args.platform == 'ios':
            metadata = plistlib.loads((args.app / 'Info.plist').read_bytes())
            assert metadata['CFBundleIdentifier'] == IOS_BUNDLE
            assert 'iPhoneSimulator' in metadata['CFBundleSupportedPlatforms']
            command(['xcrun', 'simctl', 'install', args.device, str(args.app)])
            container = command(['xcrun', 'simctl', 'get_app_container', args.device, IOS_BUNDLE, 'data']).stdout.strip()
            ios_root = Path(container) / 'Library/Application Support' / root_name
            if args.cross_chapter:
                for suffix in ['', '-wal', '-shm']:
                    (ios_root / ('library.sqlite' + suffix)).unlink(missing_ok=True)
            value = wda('/session', {'capabilities': {'alwaysMatch': {'shouldWaitForQuiescence': False}}})
            session = value.get('sessionId') or value['value']['sessionId']
            result = command(['xcrun', 'simctl', 'launch', '--terminate-running-process', args.device, IOS_BUNDLE])
            app_pid = int(re.findall(r': (\d+)', result.stdout)[-1])
        else:
            assert args.device.startswith('emulator-')
            assert command(adb + ['shell', 'getprop', 'ro.kernel.qemu']).stdout.strip() == '1'
            command(adb + ['install', '-r', str(args.app)])
            command(adb + ['shell', 'am', 'force-stop', ANDROID_PACKAGE])
            if args.cross_chapter:
                command(adb + ['shell', 'run-as', ANDROID_PACKAGE, 'rm', '-f',
                               *['files/' + root_name + '/library.sqlite' + suffix for suffix in ['', '-wal', '-shm']]])
            activity = command(adb + ['shell', 'cmd', 'package', 'resolve-activity', '--brief', ANDROID_PACKAGE]).stdout.strip().splitlines()[-1]
            assert activity.startswith(ANDROID_PACKAGE + '/')
            command(adb + ['shell', 'am', 'start', '-W', '-n', activity])
            app_pid = int(command(adb + ['shell', 'pidof', ANDROID_PACKAGE]).stdout.split()[0])
        print('Launched native paging probe', args.platform, app_pid, flush=True)
        select = wait('select-request.json')
        if args.body:
            native_pointer(select, select['bodyTarget'], hold_ms=8000 if args.cross_chapter else 4000, start_hold_ms=900)
        else:
            native_pointer(select)
            if args.whole:
                wait('all-request.json')
                menu_action(['Select all', 'Select All', '全选'])
            drag = wait('drag-request.json')
            source = dict(drag['handle'], devicePixelRatio=drag['devicePixelRatio'])
            native_pointer(source, drag, hold_ms=200 if args.whole else 8000 if args.cross_chapter else 4000 if args.windowed else 1300)
        wait('menu-request.json')
        menu_action(['Highlight', '高亮'])
        report = wait('report.json')
        if args.cross_chapter:
            (args.output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
            assert report['passed'], report
            assert report['crossChapter'] and report['startHandle'] == args.start_handle and report['scroll'] == args.scroll
            assert report['body'] == args.body
            if args.body:
                events = report['selectionPointerEvents']
                downs = [event for event in events if event['type'] == 'PointerDownEvent']
                ups = [event for event in events if event['type'] == 'PointerUpEvent']
                assert len(downs) == len(ups) == 1 and downs[0]['pointer'] == ups[0]['pointer']
                assert all(event['kind'] == 'touch' and event['pointer'] == downs[0]['pointer'] for event in events)
            assert report['rtl'] == (not args.ltr) and report['spread'] == args.spread and report['mixed'] == args.mixed
            if args.mixed:
                assert set(report['glyphDirections']) == {'ltr', 'rtl'}
            assert report['locatorType'] == 'text-multi-range' and report['fullChapterReads'] == 0
            assert report['releaseStable'] and report['oppositeEndpointStayed'] and not report['frameworkErrors']
            first_pid = app_pid
            if args.platform == 'ios':
                result = command(['xcrun', 'simctl', 'launch', '--terminate-running-process', args.device, IOS_BUNDLE])
                app_pid = int(re.findall(r': (\d+)', result.stdout)[-1])
            else:
                command(adb + ['shell', 'am', 'force-stop', ANDROID_PACKAGE])
                command(adb + ['shell', 'am', 'start', '-W', '-n', activity])
                app_pid = int(command(adb + ['shell', 'pidof', ANDROID_PACKAGE]).stdout.split()[0])
            assert app_pid != first_pid
            restored = wait('restore-report.json')
            (args.output / 'restore-report.json').write_text(json.dumps(restored, indent=2) + '\n')
            assert restored['passed'] and restored['recordCount'] == 1, restored
            for field in ['id', 'quote', 'note', 'color', 'createdAt', 'updatedAt', 'locatorType', 'locatorValue']:
                assert restored[field] == report[field], field
            assert not restored['frameworkErrors']
            print('Native cross-chapter selection and new process SQLite recovery PASS', flush=True)
            return
        assert report['passed'] and report['rtl'] == (not args.ltr) and report['legacy'] == args.legacy
        assert report['whole'] == args.whole
        assert report['windowed'] == args.windowed and report['scroll'] == args.scroll
        assert report['body'] == args.body
        assert report.get('startHandle', False) == args.start_handle
        assert report.get('spread', False) == args.spread
        assert report.get('mixed', False) == args.mixed
        if args.windowed:
            assert len(report['windowsAtRelease']) > 2
            if args.start_handle:
                assert report['bandStartAtRelease'] < report['initialBandStart']
            else:
                assert report['bandEndAtRelease'] > report.get('initialBandEnd', report['initialBandCharacters'])
            assert report['fullChapterReads'] == 0
            if args.start_handle:
                assert report['canonicalAnnotation']['start'] < report['initialBandStart']
            else:
                assert report['canonicalAnnotation']['end'] > report.get('initialBandEnd', report['initialBandCharacters'])
            assert report['readsAtPointerRelease'] == report['readsAfterWait']
            assert report['readingSourceAtRelease'] == report['readingSourceAfterWait']
            released = report['selectionAtPointerRelease']
            assert released['sourceStart'] == report['canonicalAnnotation']['start']
            assert released['sourceEnd'] == report['canonicalAnnotation']['end']
        assert report['fixedStartStayed'] and (args.whole or args.windowed or report['pageAtRelease'] >= 2)
        assert (report['pageAtRelease'] == report['pageAfterReleaseWait'] or
                (args.start_handle and report['bandStartAfterWait'] < report['bandStartAtPointerRelease']))
        if args.start_handle:
            assert report['oppositeEndpointStayed']
            assert report['canonicalAnnotation']['end'] == report['initialCanonicalSelection']['end']
        elif not args.body:
            assert report['initialSelection']['start'] == report['finalSelection']['start']
        else:
            assert report['canonicalAnnotation']['start'] <= report['initialCanonicalSelection']['start']
            assert report['canonicalAnnotation']['end'] >= report['initialCanonicalSelection']['end']
        if args.whole:
            assert report['finalSelection']['end'] < report['initialSelection']['end']
            assert report['allSelectionCharacters'] == report['canonicalCharacters']
            assert report['restoredEndpoint'] == report['canonicalAnnotation']['end']
            assert report['fullChapterReads'] == 1
        elif args.start_handle:
            assert report['canonicalAnnotation']['start'] < report['initialCanonicalSelection']['start']
        else:
            assert report['finalSelection']['end'] > report['initialSelection']['end']
        assert len([p for p in report['pointerEvents'] if p['type'] == 'PointerDownEvent']) >= (2 if args.body else 3)
        assert not report['frameworkErrors']
        print('Native whole-chapter endpoint and exact annotation PASS' if args.whole else 'Native paging, release stop and exact annotation PASS', flush=True)
    finally:
        if app_pid is not None:
            if args.platform == 'ios':
                command(['xcrun', 'simctl', 'terminate', args.device, IOS_BUNDLE], check=False)
            else:
                command(adb + ['shell', 'am', 'force-stop', ANDROID_PACKAGE], check=False)
                command(adb + ['shell', 'rm', '-f', '/data/local/tmp/fbooks-paging-selection.xml'], check=False)


if __name__ == '__main__':
    main()
