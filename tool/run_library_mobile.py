#!/usr/bin/env python3
"""用 WDA 原生输入验证隔离宿主的元数据与双书书单，保留每步数据库快照。"""
import argparse
import json
import plistlib
import re
import shlex
import shutil
import subprocess
import time
import urllib.request
from pathlib import Path
from xml.etree import ElementTree

BUNDLE = 'com.github.vonhezhou.fbooks.flowConversionAcceptance'
PACKAGE = 'com.github.vonhezhou.fbooks.flow_conversion_acceptance'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', required=True)
    parser.add_argument('--platform', choices=['ios', 'android'], default='ios')
    parser.add_argument('--adb', default='adb')
    parser.add_argument('--app', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--run', default='library-mobile-20261127-01')
    parser.add_argument('--wda-url', default='http://127.0.0.1:18124')
    parser.add_argument('--resume-initial', action='store_true',
                        help='仅复用尚未保存任何编辑的隔离数据库；原日志保留')
    parser.add_argument('--creation-only', action='store_true',
                        help='仅接续已完成元数据保存与旧书单删除的隔离组')
    parser.add_argument('--mansou-manifest', type=Path)
    args = parser.parse_args()
    if args.platform == 'android':
        args.adb = shutil.which(args.adb) or args.adb
    args.output.mkdir(parents=True, exist_ok=False)
    actions = []
    snapshots = []
    session = None

    def adb(*values, check=True):
        return subprocess.run([args.adb, '-s', args.device, *values], check=check,
                              capture_output=True, text=True, timeout=40)

    def sim(*values):
        return subprocess.run(['xcrun', 'simctl', *values], check=True,
                              capture_output=True, text=True, timeout=40).stdout.strip()

    def wda(path, body=None, method=None):
        req = urllib.request.Request(
            args.wda_url + path,
            data=None if body is None else json.dumps(body).encode(),
            headers={'Content-Type': 'application/json'}, method=method)
        with urllib.request.urlopen(req, timeout=30) as response:
            result = json.load(response)
        if isinstance(result.get('value'), dict) and 'error' in result['value']:
            raise RuntimeError(result['value'])
        return result

    assert Path(args.run).name == args.run and args.run not in ['.', '..']
    if args.platform == 'ios':
        info = plistlib.loads((args.app / 'Info.plist').read_bytes())
        assert info['CFBundleIdentifier'] == BUNDLE
        assert 'iPhoneSimulator' in info['CFBundleSupportedPlatforms']
        devices = json.loads(sim('list', 'devices', '--json'))['devices']
        device = next(d for group in devices.values() for d in group
                      if d['udid'] == args.device and d['state'] == 'Booted')
        assert wda('/status')['value']['ios']['simulatorVersion']
        assert wda('/wda/device/info')['value']['name'] == device['name']
        sim('install', args.device, str(args.app))
        container = Path(sim('get_app_container', args.device, BUNDLE, 'data'))
        root = container / 'Library/Application Support' / args.run
        assert args.resume_initial or args.creation_only or not root.exists(), 'Preserve previous evidence; use a new run and rebuild'
        result = wda('/session', {'capabilities': {'alwaysMatch': {
            'shouldWaitForQuiescence': False, 'waitForIdleTimeout': 0,
            'disableAutomaticScreenshots': True}}})
        session = result.get('sessionId') or result['value']['sessionId']
        endpoint = '/session/' + session
    else:
        assert re.fullmatch(r'emulator-\d+', args.device), 'Dedicated emulator required'
        assert adb('shell', 'getprop', 'ro.kernel.qemu').stdout.strip() == '1'
        sdk = Path(args.adb).resolve().parent.parent
        aapt = sorted((sdk / 'build-tools').glob('*/aapt'), reverse=True)[0]
        badging = subprocess.run([str(aapt), 'dump', 'badging', str(args.app)],
                                 check=True, capture_output=True, text=True).stdout
        assert re.search(r"^package: name='" + re.escape(PACKAGE) + "'", badging)
        adb('install', '-r', str(args.app))
        root = Path('files') / args.run
        assert args.resume_initial or args.creation_only or adb('shell', 'run-as', PACKAGE, 'test', '-e', str(root),
                                          check=False).returncode != 0, 'Previous evidence must be preserved'
    app_pid = None
    native_title = 'Manage server sources' if args.mansou_manifest else 'Edit first'

    def write_file(name, value):
        assert Path(name).name == name
        if args.platform == 'ios':
            root.mkdir(parents=True, exist_ok=True)
            (root / name).write_text(value)
        else:
            adb('shell', 'run-as', PACKAGE, 'mkdir', '-p', str(root))
            script = 'printf %s ' + shlex.quote(value) + ' > ' + shlex.quote(str(root / name))
            adb('shell', 'run-as', PACKAGE, 'sh', '-c', shlex.quote(script))

    def remove_file(name):
        if args.platform == 'ios':
            (root / name).unlink()
        else:
            adb('shell', 'run-as', PACKAGE, 'rm', str(root / name))

    if args.mansou_manifest:
        manifest = json.loads(args.mansou_manifest.read_text())
        assert len(manifest['sources']) == 2
        assert all(item['name'].startswith('Fbooks acceptance ' + manifest['nonce'])
                   for item in manifest['sources'])
        write_file('config.json', json.dumps(manifest))

    def read_state():
        if args.platform == 'ios':
            state = root / 'state.json'
            return json.loads(state.read_text()) if state.exists() else None
        result = adb('shell', 'run-as', PACKAGE, 'cat', str(root / 'state.json'),
                     check=False)
        return json.loads(result.stdout) if result.returncode == 0 and result.stdout.strip() else None

    def snapshot(label, operation='snapshot'):
        token = str(time.monotonic_ns())
        deadline = time.monotonic() + 30
        if args.platform == 'ios':
            while not root.exists():
                assert time.monotonic() < deadline, 'Probe root not created'
                time.sleep(.05)
            staged = root / 'request.tmp'
            staged.write_text(json.dumps({'token': token, 'operation': operation}))
            staged.replace(root / 'request.json')
        else:
            while adb('shell', 'run-as', PACKAGE, 'test', '-d', str(root),
                      check=False).returncode:
                assert time.monotonic() < deadline, 'Probe root not created'
                time.sleep(.05)
            payload = json.dumps({'token': token, 'operation': operation})
            script = ('printf %s ' + shlex.quote(payload) + ' > ' +
                      shlex.quote(str(root / 'request.tmp')) + ' && mv ' +
                      shlex.quote(str(root / 'request.tmp')) + ' ' +
                      shlex.quote(str(root / 'request.json')))
            adb('shell', 'run-as', PACKAGE, 'sh', '-c', shlex.quote(script))
        while time.monotonic() < deadline:
            value = read_state()
            if value:
                if value['token'] == token and value['pid'] == app_pid:
                    assert not value['frameworkErrors'], value['frameworkErrors']
                    filename = str(len(snapshots)).zfill(3) + '-' + label + '.json'
                    (args.output / filename).write_text(
                        json.dumps(value, ensure_ascii=False, indent=2) + '\n')
                    snapshots.append({'label': label, 'pid': app_pid, 'file': filename})
                    return value
            time.sleep(.05)
        raise RuntimeError('No matching snapshot: ' + label)

    def launch():
        nonlocal app_pid
        if args.platform == 'android':
            adb('shell', 'am', 'force-stop', PACKAGE)
            adb('shell', 'am', 'start', '-n', PACKAGE + '/.MainActivity')
            deadline = time.monotonic() + 30
            while time.monotonic() < deadline:
                result = adb('shell', 'pidof', PACKAGE, check=False)
                if result.returncode == 0 and result.stdout.strip():
                    app_pid = int(result.stdout.strip())
                    window = adb('shell', 'dumpsys', 'window').stdout
                    focused = next((line for line in window.splitlines()
                                    if 'mCurrentFocus=' in line), '')
                    if PACKAGE in focused:
                        native_path = '/data/local/tmp/fbooks-library-ready.xml'
                        adb('shell', 'uiautomator', 'dump', native_path)
                        raw = adb('shell', 'cat', native_path).stdout
                        nodes = ElementTree.fromstring(raw).iter('node')
                        if any(node.get('package') == PACKAGE and
                               node.get('content-desc') == native_title and
                               node.get('enabled') == 'true' for node in nodes):
                            (args.output / ('native-ready-' + str(app_pid) + '.xml')).write_text(raw)
                            return
                time.sleep(.05)
            raise RuntimeError('Android process did not start')
        app_pid = int(sim('launch', '--terminate-running-process', args.device,
                          BUNDLE).split(':')[-1])
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            active = wda(endpoint + '/wda/activeAppInfo')['value']
            if active['bundleId'] == BUNDLE and active['pid'] == app_pid:
                elements = wda(endpoint + '/elements', {
                    'using': 'predicate string',
                    'value': 'name == ' + json.dumps(native_title)})['value']
                if elements:
                    element = next(iter(elements[0].values()))
                    if wda(endpoint + '/element/' + element + '/attribute/hittable')['value']:
                        return
            time.sleep(.1)
        raise RuntimeError('Independent app not foreground')

    def touch(x, y):
        if args.platform == 'android':
            density = float(adb('shell', 'wm', 'density').stdout.strip().split()[-1]) / 160
            adb('shell', 'input', 'tap', str(round(x * density)), str(round(y * density)))
            return
        wda(endpoint + '/actions', {'actions': [{
            'type': 'pointer', 'id': 'library-finger',
            'parameters': {'pointerType': 'touch'}, 'actions': [
                {'type': 'pointerMove', 'duration': 0, 'x': round(x), 'y': round(y)},
                {'type': 'pointerDown', 'button': 0},
                {'type': 'pointerMove', 'duration': 120, 'x': round(x), 'y': round(y)},
                {'type': 'pointerUp', 'button': 0}]}]})

    def tap(label):
        deadline = time.monotonic() + 30
        previous = None
        while time.monotonic() < deadline:
            value = snapshot('before-' + str(len(actions)))
            target = value['controls'].get(label)
            if (target and target['width'] > 0 and target['height'] > 0
                    and 0 < target['x'] < value.get('logicalWidth', float('inf'))
                    and 0 < target['y'] < value.get('logicalHeight', float('inf')) - value['keyboardInset']):
                geometry = [target[key] for key in ['x', 'y', 'width', 'height']]
                geometry.append(value['keyboardInset'])
                if previous is None or any(abs(a - b) > .25 for a, b in zip(previous, geometry)):
                    previous = geometry
                    time.sleep(.1)
                    continue
                touch(target['x'], target['y'])
                actions.append({'kind': 'native-touch', 'label': label,
                                'pid': app_pid, 'target': target})
                time.sleep(.4)
                after = snapshot('after-' + str(len(actions)))
                while len(after['pointerDowns']) <= len(value['pointerDowns']):
                    assert time.monotonic() < deadline, 'Native touch not delivered'
                    time.sleep(.05)
                    after = snapshot('await-pointer-' + str(len(actions)))
                return
            previous = None
            time.sleep(.1)
        raise RuntimeError('Control not found: ' + label)

    def type_text(text, key='metadata-title'):
        # 新建弹窗自动聚焦；键盘动画会移动输入框，不能再次点击旧矩形。
        if key != 'new-collection-name':
            tap(key)
        state = snapshot('keyboard-' + str(len(actions)))
        deadline = time.monotonic() + 30
        while state['keyboardInset'] <= 0:
            assert time.monotonic() < deadline, 'Native software keyboard absent'
            time.sleep(.05)
            state = snapshot('keyboard-' + str(len(actions)))
        if args.platform == 'ios':
            result = wda(endpoint + '/elements', {
                'using': 'predicate string', 'value': 'type == "XCUIElementTypeTextField"'})
            elements = result['value']
            assert elements, 'Native editable text field absent'
            element = next(iter(elements[0].values()))
            wda(endpoint + '/element/' + element + '/clear', {})
            wda(endpoint + '/element/' + element + '/value', {'value': list(text)})
        else:
            previous = state['controls'][key].get('text') or next(iter(state.get('focusedInputs', [])), '')
            adb('shell', 'input', 'keyevent', 'KEYCODE_MOVE_END')
            if previous:
                adb('shell', 'input', 'keyevent', *(['KEYCODE_DEL'] * len(previous)))
            adb('shell', 'input', 'text', text.replace(' ', '%s'))
        actions.append({'kind': 'native-keyboard', 'text': text, 'pid': app_pid})
        value = snapshot('typed-' + str(len(actions)))
        if key == 'mansou-query':
            assert text in value['focusedInputs']
        else:
            assert value['controls'][key]['text'] == text

    def hide_keyboard():
        if args.platform == 'android':
            adb('shell', 'input', 'keyevent', 'KEYCODE_BACK')
        else:
            wda(endpoint + '/wda/keys', {'value': ['\n']})
        deadline = time.monotonic() + 30
        while snapshot('keyboard-dismissed')['keyboardInset'] > 0:
            assert time.monotonic() < deadline, 'Keyboard not dismissed'
            time.sleep(.05)

    def swipe(up):
        before = snapshot('before-scroll')
        x = before['logicalWidth'] * .5
        start = before['logicalHeight'] * (.8 if up else .3)
        finish = before['logicalHeight'] * (.3 if up else .8)
        if args.platform == 'android':
            ratio = float(adb('shell', 'wm', 'density').stdout.strip().split()[-1]) / 160
            adb('shell', 'input', 'swipe', str(round(x * ratio)), str(round(start * ratio)),
                str(round(x * ratio)), str(round(finish * ratio)), '350')
        else:
            wda(endpoint + '/actions', {'actions': [{
                'type': 'pointer', 'id': 'source-scroll', 'parameters': {'pointerType': 'touch'},
                'actions': [{'type': 'pointerMove', 'duration': 0, 'x': round(x), 'y': round(start)},
                            {'type': 'pointerDown', 'button': 0},
                            {'type': 'pointerMove', 'duration': 350, 'x': round(x), 'y': round(finish)},
                            {'type': 'pointerUp', 'button': 0}]}]})
        actions.append({'kind': 'native-scroll', 'up': up, 'pid': app_pid})
        time.sleep(.5)
        after = snapshot('after-scroll')
        assert len(after['pointerDowns']) > len(before['pointerDowns'])
        return before, after

    def mansou_flow():
        deadline = time.monotonic() + 30
        while True:
            ready = snapshot('sources-loaded')
            if any(key.startswith('select-') and key != 'select-visible-managed-sources'
                   for key in ready['controls']):
                break
            assert time.monotonic() < deadline, 'Real source list did not load'
            time.sleep(.1)
        assert any('Changes apply to everyone using this server' in text for text in ready['texts'])
        before, after = swipe(True)
        def visible_ids(state):
            return {key for key, rect in state['controls'].items()
                    if key.startswith('select-') and key != 'select-visible-managed-sources'
                    and 0 < rect['y'] < state['logicalHeight']}
        assert visible_ids(before) != visible_ids(after), 'Long-list scroll did not change visible sources'
        swipe(False)
        for _ in range(6):
            state = snapshot('return-to-search-header')
            query_rect = state['controls']['mansou-query']
            viewport = state['controls']['mansou-managed-sources']
            if query_rect['y'] - query_rect['height'] / 2 >= viewport['y'] - viewport['height'] / 2:
                break
            swipe(False)
        else:
            raise RuntimeError('Search header did not return to the visible viewport')
        query = 'Fbooks acceptance ' + manifest['nonce']
        type_text(query, 'mansou-query')
        hide_keyboard()
        filtered = snapshot('test-source-filter')
        keys = ['select-novel-' + item['id'] for item in manifest['sources']]
        assert set(key for key in filtered['controls'] if key.startswith('select-novel-')) == set(keys)
        tap('select-visible-managed-sources')
        selected = snapshot('two-test-sources-selected')
        assert all(selected['controls'][key]['selected'] is True for key in keys)
        write_file('fail-write', 'simulated external 503')
        tap('Enable')
        failed = snapshot('batch-failure')
        assert '2 source changes failed. Retry keeps the original target.' in failed['texts']
        assert failed['managementCalls'][-1]['simulatedFailure'] is True
        remove_file('fail-write')
        tap('Retry')
        enabled = snapshot('batch-retried')
        assert all(enabled['controls']['enabled-novel-' + item['id']]['selected'] is True
                   for item in manifest['sources'])
        assert enabled['managementCalls'][-1]['ids'] == failed['managementCalls'][-1]['ids']
        assert enabled['managementCalls'][-1]['value'] is True
        assert all(enabled['controls'][key]['selected'] is False for key in keys)
        tap('select-visible-managed-sources')
        tap('Disable')
        disabled = snapshot('batch-disabled')
        assert all(disabled['controls']['enabled-novel-' + item['id']]['selected'] is False
                   for item in manifest['sources'])
        favorite = 'favorite-novel-' + manifest['sources'][0]['id']
        tap(favorite)
        favorite_on = snapshot('favorite-on')
        assert favorite_on['managementCalls'][-1]['value'] is True
        assert favorite_on['controls'][favorite]['selected'] is True
        tap(favorite)
        favorite_off = snapshot('favorite-off')
        assert favorite_off['managementCalls'][-1]['value'] is False
        assert favorite_off['controls'][favorite]['selected'] is False
        first_pid = app_pid
        launch()
        reopened = snapshot('reopened')
        assert first_pid != app_pid and reopened['managementCalls'] == []
        report = {'passed': True, 'platform': args.platform + '-simulator', 'mansou': True,
                  'processes': [first_pid, app_pid], 'actions': actions, 'snapshots': snapshots,
                  'simulatedFailure': '503 injected at management service boundary; not a NUC 503',
                  'limitations': ['ASCII simulator input only; physical devices and required-auth deployment unverified']}
        (args.output / 'summary.json').write_text(json.dumps(report, indent=2) + '\n')
        print(json.dumps({'passed': True, 'mansou': True, 'processes': report['processes'],
                          'actions': len(actions)}), flush=True)

    try:
        launch()
        if args.mansou_manifest:
            mansou_flow()
            return
        initial = snapshot('initial')
        if args.creation_only:
            assert initial['publications']['first']['title'] == 'Saved native title'
            assert initial['publications']['first']['rating'] == 4
            assert initial['collections'] == {}
            saved = initial
            tap('Manage both')
        else:
            assert initial['publications']['first']['title'] == 'Source first'
            assert initial['publications']['first']['rating'] is None
            assert initial['publications']['second']['title'] == 'Source second'
            assert initial['collections'] == {
                'custom': {'name': 'Native collection', 'members': []}}
            tap('Edit first')
            type_text('Cancelled native draft')
            tap('Cancel')
            cancelled = snapshot('cancelled')
            assert cancelled['publications'] == initial['publications']

            tap('Edit first')
            tap('metadata-rating-4')
            type_text('Saved native title')
            snapshot('read-only', 'readOnly')
            tap('metadata-save')
            failed = snapshot('metadata-failed')
            assert failed['publications'] == initial['publications']
            assert failed['controls']['metadata-title']['text'] == 'Saved native title'
            assert 'Unable to save. Your edits are retained; please retry.' in failed['texts']
            snapshot('writable', 'writable')
            tap('metadata-save')
            saved = snapshot('metadata-saved')
            assert saved['publications']['first']['title'] == 'Saved native title'
            assert saved['publications']['first']['rating'] == 4
            assert saved['publications']['first']['sourceTitle'] == 'Source first'

            tap('Manage both')
            snapshot('collection-read-only', 'readOnly')
            tap('collection-membership-custom')
            failed = snapshot('membership-failed')
            assert failed['collections']['custom']['members'] == []
            assert 'Unable to update this collection. No changes were saved. Retry.' in failed['texts']
            snapshot('collection-writable', 'writable')
            tap('collection-membership-retry-custom')
            joined = snapshot('membership-saved')
            assert joined['collections']['custom']['members'] == ['first', 'second']

            tap('delete-collection-membership-custom')
            tap('Cancel')
            cancelled_delete = snapshot('delete-cancelled')
            assert cancelled_delete['collections'] == joined['collections']
            snapshot('delete-read-only', 'readOnly')
            tap('delete-collection-membership-custom')
            tap('Delete')
            failed_delete = snapshot('delete-failed')
            assert failed_delete['collections'] == joined['collections']
            assert 'collection-membership-retry-custom' in failed_delete['controls']
            snapshot('delete-writable', 'writable')
            tap('collection-membership-retry-custom')
            assert 'Delete' in snapshot('delete-reconfirmed')['controls']
            tap('Cancel')
            assert snapshot('delete-retry-cancelled')['collections'] == joined['collections']
            tap('delete-collection-membership-custom')
            tap('Delete')
            deleted = snapshot('deleted')
            assert 'custom' not in deleted['collections']
            assert deleted['publications'] == saved['publications']

        tap('New collection')
        type_text('Native created', 'new-collection-name')
        snapshot('create-read-only', 'readOnly')
        tap('Create')
        failed_create = snapshot('create-failed')
        assert failed_create['collections'] == {}
        assert failed_create['controls']['new-collection-name']['text'] == 'Native created'
        assert 'new-collection-error' in failed_create['controls']
        snapshot('create-writable', 'writable')
        tap('Create')
        created = snapshot('created')
        assert len(created['collections']) == 1
        new_collection = next(iter(created['collections'].values()))
        assert new_collection['name'] == 'Native created'
        assert new_collection['members'] == ['first', 'second']
        tap('Done')
        first_pid = app_pid
        launch()
        restored = snapshot('restored')
        assert first_pid != app_pid
        assert restored['publications'] == saved['publications']
        assert restored['collections'] == created['collections']
        if not args.creation_only:
            assert len(joined['pointerDowns']) >= 10
        report = {'passed': True, 'platform': args.platform + '-simulator',
                  'nativeInput': True, 'creationOnly': args.creation_only,
                  'processes': [first_pid, app_pid],
                  'actions': actions, 'snapshots': snapshots,
                  'limitations': ['ASCII input only; no CJK IME or physical-device claim',
                                  'Production dialogs and repositories in isolated shell; navigation not covered',
                                  'Tablet/desktop native input and full app navigation not covered']}
        (args.output / 'summary.json').write_text(json.dumps(report, indent=2) + '\n')
        print(json.dumps({'passed': True, 'processes': report['processes'],
                          'actions': len(actions)}), flush=True)
    except Exception as error:
        (args.output / 'failure.json').write_text(json.dumps({
            'error': str(error), 'pid': app_pid, 'actions': actions,
            'snapshots': snapshots}, indent=2) + '\n')
        raise
    finally:
        if session:
            wda(endpoint, method='DELETE')


if __name__ == '__main__':
    main()
