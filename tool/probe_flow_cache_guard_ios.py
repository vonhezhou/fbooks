"""在独立 iOS 模拟器宿主中验收缓存锁；持锁者为 macOS Python 进程。"""
import argparse
import fcntl
import json
from pathlib import Path
import shutil
import subprocess
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--simulator', required=True)
    parser.add_argument('--app', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    bundle = 'com.github.vonhezhou.fbooks.flowConversionAcceptance'

    def sim(*command, check=True):
        result = subprocess.run(['xcrun', 'simctl', *command], capture_output=True, text=True)
        if check and result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout.strip()

    # 安装前核对真实产物身份，不能用产品包覆盖正式 App。
    identity = subprocess.run(
        ['/usr/libexec/PlistBuddy', '-c', 'Print :CFBundleIdentifier', str(args.app / 'Info.plist')],
        capture_output=True, text=True, check=True,
    ).stdout.strip()
    if identity != bundle:
        raise RuntimeError('Only the isolated acceptance application is allowed')
    sim('install', args.simulator, str(args.app))
    sim('terminate', args.simulator, bundle, check=False)
    container = Path(sim('get_app_container', args.simulator, bundle, 'data'))
    root = container / 'Library/Application Support/epub-cache-lock-20261123'
    # 只重置本探针的目录，不移除整个应用容器或其他验收记录。
    if root.exists():
        shutil.rmtree(root)
    sim('launch', args.simulator, bundle)

    def wait_file(name):
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            marker = root / name
            if marker.exists():
                return marker.read_text()
            report = root / 'report.json'
            if report.exists() and json.loads(report.read_text()).get('passed') is False:
                raise RuntimeError(report.read_text())
            time.sleep(.05)
        raise RuntimeError('Timeout: ' + name)

    try:
        for mode in ['gate', 'external']:
            cache = Path(wait_file(mode + '-request'))
            if cache != root / 'cache':
                raise RuntimeError('Unexpected cache path')
            gate = (cache / '.maintenance-lock').open('a+b')
            lease = None
            held = gate
            try:
                fcntl.lockf(gate, fcntl.LOCK_EX | fcntl.LOCK_NB)
                if mode == 'external':
                    candidate = cache / '.lease-Host123'
                    candidate.mkdir()
                    lease = candidate
                    held = (lease / 'lock').open('a+b')
                    fcntl.lockf(held, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    gate.close()
                (root / (mode + '-ready')).write_text('ready')
                wait_file(mode + '-release')
            finally:
                held.close()
                if not gate.closed:
                    gate.close()
                if lease is not None:
                    (lease / 'lock').unlink(missing_ok=True)
                    lease.rmdir()
            (root / (mode + '-done')).write_text('done')
        result = json.loads(wait_file('report.json'))
        result.update({
            'externalLockHolder': 'macOS host Python fcntl process, same simulator-container filesystem',
            'debugBuild': True,
        })
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(result, indent=2) + '\n')
        print(json.dumps(result, indent=2))
        if not result['passed']:
            raise RuntimeError('Native probe failed')
    finally:
        sim('terminate', args.simulator, bundle, check=False)


if __name__ == '__main__':
    main()
