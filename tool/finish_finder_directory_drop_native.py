"""在已真实拖入目录后，操作系统入口面板并核对取消或文档快照。"""

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import time
import zipfile

from run_finder_batch_drop_native import INPUT, OUTPUT, STATE, local_path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--drop-output', required=True, type=Path)
    parser.add_argument('--action', required=True, choices=['cancel', 'confirm'])
    args = parser.parse_args()
    root = args.drop_output.resolve()
    assert root.is_relative_to(OUTPUT) and (root / 'directory-drop.json').is_file()
    assert not (root / 'entry-result.json').exists(), 'Preserve prior result'
    before = json.loads((root / 'before.json').read_text())
    expected_pid = before['pid']

    def ax(body, *values):
        script = ('on run argv\ntell application "System Events"\n'
                  'tell process "FbooksSystemOpenAcceptance"\n'
                  f'if unix id is not {expected_pid} then error "Wrong acceptance process"\n'
                  + body + '\nend tell\nend tell\nend run')
        return subprocess.check_output(['osascript', '-e', script, *values], text=True).strip()

    def wait(body):
        deadline = time.monotonic() + 10
        while True:
            if ax('return ' + body) == 'true':
                return
            if time.monotonic() >= deadline:
                raise RuntimeError('Native entry panel state unavailable: ' + body)
            time.sleep(0.1)

    try:
        wait('exists sheet 1 of window 1')
        entry = INPUT / 'document-folder-20261127/index.md'
        original = {p.name: p.read_bytes() for p in entry.parent.iterdir() if p.is_file()}
        if args.action == 'confirm':
            assert all(entry not in map(local_path, book['assets'])
                       for book in before['publications']), 'Confirm expects a fresh document'
        if args.action == 'cancel':
            ax('click button "Cancel" of splitter group 1 of sheet 1 of window 1')
        else:
            ax('set frontmost to true')
            wait('frontmost')
            ax('if frontmost is false then error "Wrong foreground"\n'
               'keystroke "g" using {command down, shift down}')
            wait('exists sheet 1 of sheet 1 of window 1')
            value = ax('set value of text field 1 of sheet 1 of sheet 1 of window 1 to item 1 of argv\n'
                       'return value of text field 1 of sheet 1 of sheet 1 of window 1', str(entry))
            assert value == str(entry)
            (root / 'native-entry-value.txt').write_text(value)
            ax('if frontmost is false then error "Wrong foreground"\nkey code 36')
            wait('(count of sheets of sheet 1 of window 1) is 0')
            ax('click button "Open" of splitter group 1 of sheet 1 of window 1')
        wait('not (exists sheet 1 of window 1)')
        previous = {book['id']: book for book in before['publications']}
        expected_count = len(previous) + (args.action == 'confirm')
        deadline = time.monotonic() + 30
        while True:
            state = json.loads(STATE.read_text())
            (root / 'entry-state.json').write_text(json.dumps(state, ensure_ascii=False, indent=2))
            if len(state['publications']) == expected_count:
                break
            if time.monotonic() >= deadline:
                raise RuntimeError('Directory import did not reach expected book count')
            time.sleep(0.2)
        assert state['pid'] == expected_pid and not state['frameworkErrors']
        assert not state['readers']
        current = {book['id']: book for book in state['publications']}
        assert all(current.get(key) == book for key, book in previous.items())
        copied = []
        if args.action == 'confirm':
            new = [book for key, book in current.items() if key not in previous]
            assert len(new) == 1 and new[0]['format'] == 'markdown'
            assert entry in map(local_path, new[0]['assets'])
            bundles = [local_path(uri) for uri in new[0]['assets']
                       if local_path(uri) and local_path(uri).suffix == '.fbooksdoc']
            assert len(bundles) == 1
            with zipfile.ZipFile(bundles[0]) as archive:
                for name, data in original.items():
                    matches = [p for p in archive.namelist() if p.endswith('/' + name)]
                    assert len(matches) == 1 and archive.read(matches[0]) == data
                    copied.append(name)
        assert all((entry.parent / name).read_bytes() == data for name, data in original.items())
        report = {'action': args.action, 'pid': expected_pid, 'books': len(current),
                  'copiedDocuments': copied,
                  'originalSha256': {name: hashlib.sha256(data).hexdigest() for name, data in original.items()},
                  'state': state}
        (root / 'entry-result.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
        print(json.dumps({'action': args.action, 'pid': expected_pid, 'books': len(current), 'copied': copied}))
    except Exception as error:
        (root / 'entry-failure.json').write_text(json.dumps({'error': str(error)}, ensure_ascii=False, indent=2))
        raise


if __name__ == '__main__':
    main()
