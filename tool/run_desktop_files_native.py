"""隔离 macOS 探针的系统选择器驱动；不注入插件返回值。"""

import json
from pathlib import Path
import subprocess
import sys
import time

def ax(body,*args):
    s='on run argv\ntell application "System Events"\ntell process "FbooksFileAcceptance"\n'+body+'\nend tell\nend tell\nend run'
    return subprocess.check_output(['osascript','-e',s,*args],text=True).strip()

def wait(body):
    end=time.monotonic()+10
    while time.monotonic()<end:
        try:
            if ax(body)=='true':return
        except subprocess.CalledProcessError:pass
        time.sleep(.1)
    raise RuntimeError('Native panel state not reached')

key,path=sys.argv[1:]
assert key in ('e', 'f')
target = Path(path).resolve(strict=True)
cases = Path('/private/tmp/fbooks-desktop-file-cases-20261127').resolve()
assert target.is_relative_to(cases) or (
    key == 'f' and target == Path('/System/Library/Fonts/Supplemental/Arial.ttf')
), 'Only isolated acceptance inputs are allowed'
state_path = Path('/Users/von/Library/Containers/'
                  'com.github.vonhezhou.fbooks.flowConversionAcceptance/Data/'
                  'Library/Application Support/'
                  'com.github.vonhezhou.fbooks.flowConversionAcceptance/'
                  'desktop-files-native-20261127-01/state.json')
state = json.loads(state_path.read_text())
assert state['ready'] and not state['busy']
assert int(ax('return unix id')) == state['pid'], 'Stale acceptance process'
ax('set frontmost to true')
wait('return frontmost')
ax('keystroke (item 1 of argv) using {control down, option down}',key)
wait('return exists sheet 1 of window 1')
ax('set frontmost to true')
wait('return frontmost')
ax('keystroke "g" using {command down, shift down}')
wait('return exists sheet 1 of sheet 1 of window 1')
value=ax('set value of text field 1 of sheet 1 of sheet 1 of window 1 to item 1 of argv\nreturn value of text field 1 of sheet 1 of sheet 1 of window 1',path)
assert value==path,(value,path)
ax('key code 36')
wait('return (count of sheets of sheet 1 of window 1) is 0')
print(ax('return {value of pop up button "Where:" of splitter group 1 of sheet 1 of window 1, name of buttons of splitter group 1 of sheet 1 of window 1}'))
ax('click button "Open" of splitter group 1 of sheet 1 of window 1')
wait('return not (exists sheet 1 of window 1)')
