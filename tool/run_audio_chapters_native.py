#!/usr/bin/env python3
"""将合成音频夹具放入专用模拟器，验证真实章节解析和暂停 seek 契约。"""
import argparse
import hashlib
import json
import plistlib
import re
import shutil
import subprocess
import time
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--platform', required=True, choices=['ios', 'android'])
    parser.add_argument('--device', required=True)
    parser.add_argument('--app', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--adb', default='adb')
    parser.add_argument('--reuse-root', action='store_true')
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    bundle = 'com.github.vonhezhou.fbooks.flowConversionAcceptance'
    package = 'com.github.vonhezhou.fbooks.flow_conversion_acceptance'
    name = 'audio-chapters-native-20261127-01'
    args.adb = shutil.which(args.adb) or args.adb

    def command(values, check=True, data=None):
        return subprocess.run(values, check=check, input=data, capture_output=True,
                              text=data is None, timeout=40)

    def sim(*values):
        return command(['xcrun', 'simctl', *values]).stdout.strip()

    adb = [args.adb, '-s', args.device]
    fixtures = Path(__file__).resolve().parents[1] / 'test/fixtures/audio'
    inputs = {'ordinary': (fixtures / 'chapters.m4b').read_bytes(),
              'complex': (fixtures / 'chapters-complex-edits.m4b').read_bytes(),
              'fragmented': (fixtures / 'chapters-fragmented.m4b').read_bytes(),
              'broken': bytes([0, 0, 0, 10]) + b'moov'}
    if args.platform == 'ios':
        info = plistlib.loads((args.app / 'Info.plist').read_bytes())
        assert info['CFBundleIdentifier'] == bundle and 'iPhoneSimulator' in info['CFBundleSupportedPlatforms']
        devices = json.loads(sim('list', 'devices', '--json'))['devices']
        assert any(d['udid'] == args.device and d['state'] == 'Booted' for rows in devices.values() for d in rows)
        sim('install', args.device, str(args.app))
        root = Path(sim('get_app_container', args.device, bundle, 'data')) / 'Library/Application Support' / name
        assert args.reuse_root or not root.exists(), 'Previous probe root preserved'
        root.mkdir(parents=True, exist_ok=True)
        for key, data in inputs.items():
            (root / (key + '.m4b')).write_bytes(data)
        app_pid = int(sim('launch', '--terminate-running-process', args.device, bundle).split(':')[-1])
    else:
        assert re.fullmatch(r'emulator-\d+', args.device)
        assert command(adb + ['shell', 'getprop', 'ro.kernel.qemu']).stdout.strip() == '1'
        sdk = Path(args.adb).resolve().parent.parent
        aapt = sorted((sdk / 'build-tools').glob('*/aapt'), reverse=True)[0]
        badging = command([str(aapt), 'dump', 'badging', str(args.app)]).stdout
        assert re.search(r"^package: name='" + re.escape(package) + "'", badging)
        command(adb + ['install', '-r', str(args.app)])
        root = Path('files') / name
        assert args.reuse_root or command(adb + ['shell', 'run-as', package, 'test', '-d', str(root)], check=False).returncode != 0
        command(adb + ['shell', 'run-as', package, 'mkdir', '-p', str(root)])
        for key, data in inputs.items():
            target = str(root / (key + '.m4b'))
            command(adb + ['shell', '-T', 'run-as', package, 'sh', '-c', "'cat > " + target + "'"], data=data)
            digest = command(adb + ['shell', 'run-as', package, 'sha256sum', target]).stdout.split()[0]
            assert digest == hashlib.sha256(data).hexdigest()
        command(adb + ['shell', 'am', 'force-stop', package])
        command(adb + ['shell', 'am', 'start', '-n', package + '/.MainActivity'])
        app_pid = None
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        if args.platform == 'ios':
            report = root / 'report.json'
            value = json.loads(report.read_text()) if report.exists() else None
        else:
            if app_pid is None:
                process = command(adb + ['shell', 'pidof', package], check=False)
                if process.returncode == 0:
                    app_pid = int(process.stdout.strip())
            result = command(adb + ['shell', 'run-as', package, 'cat', str(root / 'report.json')], check=False)
            value = json.loads(result.stdout) if result.returncode == 0 else None
        if value and value['pid'] == app_pid:
            (args.output / 'report.json').write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n')
            assert value['passed'], value.get('error')
            print(json.dumps({'passed': True, 'platform': args.platform, 'pid': app_pid,
                              'samples': len(value['samples']), 'pausedSeeks': 9}))
            return
        time.sleep(.1)
    raise RuntimeError('No current-process native audio report within the original 60-second deadline')


if __name__ == '__main__':
    main()
