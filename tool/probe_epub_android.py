#!/usr/bin/env python3
"""运行专用 Android 验收包；不安装 APK，不读取正式应用，不下载文件。"""
import argparse
import json
import subprocess
import time
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--adb', default='adb')
    parser.add_argument('--serial', required=True)
    parser.add_argument('--package', default='com.github.vonhezhou.fbooks.flow_conversion_acceptance')
    parser.add_argument('--reset', action='store_true', help='仅删除本探针专用目录，重测首次转换')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.package != 'com.github.vonhezhou.fbooks.flow_conversion_acceptance':
        parser.error('Only the isolated acceptance application is allowed')
    base = [args.adb, '-s', args.serial]
    root = 'files/epub-moby-native-20261122'

    def adb(*command, check=True):
        return subprocess.run(base + list(command), capture_output=True, text=True, check=check)

    def owned(*command, check=True):
        return adb('shell', 'run-as', args.package, *command, check=check)

    def report():
        for label in ['reopen', 'first']:
            result = owned('cat', f'{root}/report-{label}.json', check=False)
            if result.returncode == 0:
                return json.loads(result.stdout)
        return None

    adb('shell', 'am', 'force-stop', args.package)
    # 先释放先前因验收宿主故障遗留的辅助进程；它只等待本文件，不修改产物。
    ready = owned('test', '-e', f'{root}/external-ready', check=False).returncode == 0
    done = owned('test', '-e', f'{root}/external-done', check=False).returncode == 0
    if ready and not done:
        owned('touch', f'{root}/external-release')
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            if owned('test', '-e', f'{root}/external-done', check=False).returncode == 0:
                break
            time.sleep(.25)
        else:
            raise RuntimeError('Cannot confirm previous helper release; probe directory retained')
    if args.reset:
        owned('rm', '-rf', root)
    else:
        for name in ['external-request', 'external-ready', 'external-release', 'external-done', 'report-reopen.json']:
            owned('rm', '-f', f'{root}/{name}')
    resolved = adb('shell', 'cmd', 'package', 'resolve-activity', '--brief', args.package).stdout.strip().splitlines()[-1]
    if not resolved.startswith(args.package + '/'):
        raise RuntimeError('Unexpected launch activity')
    art = None
    for candidate in ['/apex/com.android.art/bin/dalvikvm64', '/system/bin/dalvikvm64', '/system/bin/dalvikvm']:
        if adb('shell', 'test', '-x', candidate, check=False).returncode == 0:
            art = candidate
            break
    if art is None:
        raise RuntimeError('No ART executable available')
    adb('shell', 'am', 'start', '-n', resolved)
    deadline = time.monotonic() + 120
    while time.monotonic() < deadline:
        result = owned('cat', f'{root}/external-request', check=False)
        if result.returncode == 0 and result.stdout.strip():
            cache = result.stdout.strip()
            break
        current = report()
        if current and current.get('passed') is False:
            raise RuntimeError('Native preparation failed: ' + current.get('errorType', 'unknown'))
        time.sleep(1)
    else:
        raise RuntimeError('No native external-lease request')
    lease = subprocess.run(base + ['shell', 'run-as', args.package, art, '-cp', 'files/cache-lease.dex', 'CacheLease', cache],
                           capture_output=True, text=True, timeout=35)
    if lease.returncode:
        raise RuntimeError('ART lease helper failed: ' + lease.stderr)
    deadline = time.monotonic() + 30
    while time.monotonic() < deadline:
        current = report()
        if current and 'passed' in current:
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(json.dumps(current, indent=2) + '\n')
            if not current['passed']:
                failure = owned('cat', f'{root}/failure.txt', check=False).stdout
                raise RuntimeError(failure)
            print(json.dumps(current, indent=2))
            return
        time.sleep(.25)
    raise RuntimeError('No final native report')


if __name__ == '__main__':
    main()
