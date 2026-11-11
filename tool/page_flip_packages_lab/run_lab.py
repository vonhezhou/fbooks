#!/usr/bin/env python3
"""用调用者指定的私有材料运行独立体验工程或实书交互检查。"""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--directory', required=True)
    parser.add_argument('--flutter', default=shutil.which('flutter'))
    parser.add_argument('--mode', choices=['preview', 'smoke'], default='preview')
    parser.add_argument('--output')
    for kind in ['cbz', 'epub', 'pdf']:
        parser.add_argument('--' + kind, required=True)
    args = parser.parse_args()
    repository = Path(__file__).resolve().parents[2]
    host = Path(args.directory).resolve()
    if host == repository or repository in host.parents:
        parser.error('The generated host must be outside the repository')
    if not (host / 'pubspec.yaml').is_file() or 'name: flip_packages_lab\n' not in (host / 'pubspec.yaml').read_text():
        parser.error('Run prepare_lab.py for a dedicated flip_packages_lab first')
    if not args.flutter:
        parser.error('Pass --flutter')
    command = [args.flutter, 'drive' if args.mode == 'smoke' else 'run',
               '--profile', '--no-pub', '-d', 'macos']
    command.append('--dart-define=FLIPBOOK_PATCHED=' +
                   str((host / '.flipbook-local-fix').exists()).lower())
    if args.mode == 'smoke':
        output = Path(args.output or tempfile.mkdtemp(prefix='flip-packages-results-')).resolve()
        if output == repository or repository in output.parents:
            parser.error('Private screenshots and results must stay outside the repository')
        command += ['--driver=test_driver/integration_test.dart',
                    '--target=integration_test/smoke_test.dart',
                    '--dart-define=FLIP_LAB_OUTPUT=' + str(output)]
    else:
        command += ['--target=lib/main.dart']
    for kind in ['cbz', 'epub', 'pdf']:
        path = Path(getattr(args, kind)).expanduser().resolve()
        if not path.is_file():
            parser.error('Each input must be an existing readable file')
        command.append('--dart-define=CURL_' + kind.upper() + '_PATH=' + str(path))
    subprocess.run(command, cwd=host, check=True)


if __name__ == '__main__':
    main()
