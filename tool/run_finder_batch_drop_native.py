"""从 Finder 一次拖入多个自有样本，核对完整书库身份、结果与副本字节。"""

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import time
import urllib.parse


INPUT = Path('/private/tmp/fbooks-finder-batch-input-20261127')
OUTPUT = Path('/private/tmp/fbooks-finder-batch-native-20261127')
STATE = Path(
    '/Users/von/Library/Containers/com.github.vonhezhou.fbooks.systemOpenAcceptance/'
    'Data/Library/Application Support/com.github.vonhezhou.fbooks.systemOpenAcceptance/'
    'system-open-native-20261127-01/state.json'
)
FILES = {
    'batch first, 20261127.txt': b'Finder simultaneous first 20261127.\n',
    'batch second 20261127.txt': b'Finder simultaneous second 20261127.\n',
    'batch third 20261127.txt': b'Finder simultaneous third 20261127.\n',
}


def local_path(uri):
    parsed = urllib.parse.urlparse(uri)
    return Path(urllib.parse.unquote(parsed.path)) if parsed.scheme == 'file' else None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--case', required=True, choices=['two-new', 'repeat', 'mixed', 'directory'])
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--mouse-driver', required=True, type=Path,
                        help='提前编译 finder_drop_native.swift，避免选中文件后等待编译')
    args = parser.parse_args()
    assert args.mouse_driver.is_file()
    assert args.output.resolve().is_relative_to(OUTPUT)
    args.output.mkdir(parents=True, exist_ok=False)
    INPUT.mkdir(exist_ok=True)
    for name, content in FILES.items():
        target = INPUT / name
        if not target.exists():
            target.write_bytes(content)
        assert target.is_file() and not target.is_symlink() and target.read_bytes() == content
    names = list(FILES)[:2] if args.case != 'mixed' else list(FILES)[::2]
    if args.case == 'directory':
        names = ['document-folder-20261127']
        folder = INPUT / names[0]
        folder.mkdir(exist_ok=True)
        for name, content in {
            'index.md': '# Finder directory 20261127\n\nOriginal directory entry.\n\n[Next](chapter.md)\n',
            'chapter.md': '# Directory chapter two\n\nLinked resource body 20261127.\n',
        }.items():
            target = folder / name
            if not target.exists():
                target.write_text(content)
            assert target.is_file() and not target.is_symlink() and target.read_text() == content
    sources = [INPUT / name for name in names]
    before = json.loads(STATE.read_text())
    assert not before['readers'], 'Return to the isolated library before dragging'
    previous = {book['id']: book for book in before['publications']}
    previous_sources = {local_path(uri) for book in previous.values() for uri in book['assets']}
    identities = [source / 'index.md' if source.is_dir() else source for source in sources]
    added = sum(source not in previous_sources for source in identities)
    if args.case != 'directory':
        assert added == {'two-new': 2, 'repeat': 0, 'mixed': 1}[args.case]
    (args.output / 'before.json').write_text(json.dumps(before, ensure_ascii=False, indent=2))
    script = '''on run argv
tell application "System Events" to tell process "FbooksSystemOpenAcceptance"
 set frontmost to true
 set position of window 1 to {800, 180}
 set size of window 1 to {800, 600}
end tell
tell application "Finder"
 open (POSIX file (item 1 of argv) as alias)
 set target of front window to (POSIX file (item 1 of argv) as alias)
 set current view of front window to list view
 set bounds of front window to {40, 180, 720, 750}
 set picked to {}
 repeat with n from 2 to (count of argv)
  set end of picked to (POSIX file (item n of argv) as alias)
 end repeat
 if (count of picked) is 1 then
  select (item 1 of picked)
 else
  set selection to picked
 end if
 activate
end tell
tell application "System Events" to tell process "Finder"
 set frontmost to true
 perform action "AXRaise" of window "fbooks-finder-batch-input-20261127"
end tell
delay 0.3
tell application "System Events" to tell process "Finder"
 if frontmost is false then error "Finder not foreground"
 set fileList to outline 1 of scroll area 1 of splitter group 1 of splitter group 1 of window "fbooks-finder-batch-input-20261127"
 set pickedRows to every row of fileList whose selected is true
 if (count of pickedRows) is not ((count of argv) - 1) then error "Wrong selected row count"
 set chosen to item 1 of pickedRows
 set pos to position of image 1 of UI element 1 of chosen
 set sz to size of image 1 of UI element 1 of chosen
 set resultText to (((item 1 of pos) + (item 1 of sz) / 2) as text) & tab & (((item 2 of pos) + (item 2 of sz) / 2) as text) & tab & (unix id as text)
 repeat with rowItem in pickedRows
  set resultText to resultText & linefeed & (value of text field 1 of UI element 1 of rowItem)
 end repeat
end tell
tell application "System Events" to tell process "FbooksSystemOpenAcceptance"
 set actualPosition to position of window 1
 set actualSize to size of window 1
end tell
set resultText to resultText & linefeed & (((item 1 of actualPosition) + (item 1 of actualSize) / 2) as text) & tab & (((item 2 of actualPosition) + (item 2 of actualSize) / 2) as text)
return resultText
end run'''
    try:
        lines = subprocess.check_output(
            ['osascript', '-e', script, str(INPUT), *map(str, sources)], text=True,
        ).strip().splitlines()
        assert sorted(lines[1:1 + len(names)]) == sorted(names), 'Wrong Finder selection'
        x, y, finder_pid = map(float, lines[0].split('\t'))
        target_x, target_y = map(float, lines[1 + len(names)].split('\t'))
        selection = {'names': lines[1:1 + len(names)], 'x': x, 'y': y, 'finderPid': int(finder_pid),
                     'targetX': target_x, 'targetY': target_y}
        (args.output / 'selection.json').write_text(json.dumps(selection, indent=2))
        # 复用两端顶层窗口 PID 守卫；所选两行只发送一次鼠标拖动。
        native = subprocess.run([
            str(args.mouse_driver), str(x), str(y), str(target_x), str(target_y),
            str(int(finder_pid)), str(before['pid']),
        ], text=True, capture_output=True)
        (args.output / 'native-stderr.txt').write_text(native.stderr)
        native.check_returncode()
        event = native.stdout
        (args.output / 'native-event.txt').write_text(event)
        if args.case == 'directory':
            # 目录入口必须经真实系统面板选择；此命令只交接拖动，不伪造选择结果。
            (args.output / 'directory-drop.json').write_text(json.dumps({
                'case': args.case, 'selected': selection, 'nativeEvent': event,
                'result': 'entry-selection-required', 'directory': str(sources[0]),
            }, indent=2))
            print('Directory drag sent; verify the native entry panel before continuing')
            return
        deadline = time.monotonic() + 30
        while True:
            state = json.loads(STATE.read_text())
            (args.output / 'state.json').write_text(json.dumps(state, ensure_ascii=False, indent=2))
            ready = any(
                f'已添加 {added} 项，{2 - added} 项已在书库中' in text
                for text in state['visibleTexts']
            )
            if ready and len(state['publications']) == len(previous) + added:
                break
            if time.monotonic() >= deadline:
                raise RuntimeError('Batch result did not reach the expected library contract')
            time.sleep(0.2)
        assert state['pid'] == before['pid'] and not state['frameworkErrors']
        assert not state['readers'], 'Multiple files must remain in the library'
        current = {book['id']: book for book in state['publications']}
        assert all(current.get(key) == book for key, book in previous.items())
        hashes = {}
        for name, source in zip(names, sources):
            matches = [book for book in current.values() if source in map(local_path, book['assets'])]
            assert len(matches) == 1
            assert source.read_bytes() == FILES[name]
            copies = [local_path(uri) for uri in matches[0]['assets']]
            assert any(copy and copy != source and copy.read_bytes() == FILES[name] for copy in copies)
            hashes[name] = hashlib.sha256(source.read_bytes()).hexdigest()
        report = {'case': args.case, 'selected': selection, 'nativeEvent': event,
                  'added': added, 'duplicates': 2 - added, 'originalSha256': hashes,
                  'state': state}
        (args.output / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
        print(json.dumps({'case': args.case, 'pid': state['pid'], 'books': len(current), 'added': added}))
    except Exception as error:
        (args.output / 'failure.json').write_text(json.dumps({'error': str(error)}, ensure_ascii=False, indent=2))
        raise


if __name__ == '__main__':
    main()
