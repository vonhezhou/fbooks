#!/usr/bin/env python3
"""在仓库外创建三个发布包共用的独立体验工程。"""
import argparse
import json
from pathlib import Path
import plistlib
import shutil
import subprocess
from urllib.parse import unquote, urlparse


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--directory', required=True)
    parser.add_argument('--flutter', default=shutil.which('flutter'))
    parser.add_argument('--original-flipbook', action='store_true')
    args = parser.parse_args()
    repository = Path(__file__).resolve().parents[2]
    destination = Path(args.directory).resolve()
    if destination == repository or repository in destination.parents:
        parser.error('The generated host must be outside the repository')
    if not args.flutter:
        parser.error('Pass --flutter')
    spec = destination / 'pubspec.yaml'
    if spec.exists() and 'name: flip_packages_lab\n' not in spec.read_text():
        parser.error('The destination is not a flip_packages_lab project')
    if not spec.exists():
        subprocess.run([
            args.flutter, 'create', '--no-pub', '--platforms=macos',
            '--org', 'com.github.vonhezhou', '--project-name',
            'flip_packages_lab', str(destination),
        ], check=True)
    spec.write_text('''name: flip_packages_lab
publish_to: none
version: 1.0.0+1
environment:
  sdk: ^3.13.0
dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter
  fbooks:
    path: {repository}
  flutter_page_curl: 0.1.0
  real_page_flip: 3.2.0
  flutter_realistic_flipbook: 0.1.4
  # flutter_html 3.0.0 使用 html 0.15.7 已移除的 selector API。
  html: 0.15.6
dev_dependencies:
  flutter_test:
    sdk: flutter
  integration_test:
    sdk: flutter
  flutter_lints: ^6.0.0
flutter:
  uses-material-design: true
'''.replace('{repository}', str(repository)))
    sources = Path(__file__).resolve().parent
    (destination / 'analysis_options.yaml').write_text('''include: package:flutter_lints/flutter.yaml
analyzer:
  exclude:
    - vendor/**
''')
    text = (sources / 'main.dart.source').read_text()
    text = text.replace('__REAL_SOURCE_URI__',
                        (repository / 'tool/page_curl_lab/real_page_source.dart').as_uri())
    text = text.replace('__PAGE_KIND_URI__',
                        (repository / 'tool/page_curl_lab/page_sources.dart').as_uri())
    (destination / 'lib/main.dart').write_text(text)
    (destination / 'test/widget_test.dart').unlink(missing_ok=True)
    integration = sources / 'smoke_test.dart.source'
    if integration.exists():
        (destination / 'integration_test').mkdir(exist_ok=True)
        (destination / 'integration_test/smoke_test.dart').write_text(
            integration.read_text().replace('__PAGE_KIND_URI__',
                (repository / 'tool/page_curl_lab/page_sources.dart').as_uri()))
        (destination / 'test_driver').mkdir(exist_ok=True)
        (destination / 'test_driver/integration_test.dart').write_text(
            "import 'package:integration_test/integration_test_driver.dart';\n"
            'Future<void> main() => integrationDriver();\n')
    # 只有独立测试宿主需要直接读取调用者授权的书籍；正式工程不变。
    for name in ['DebugProfile.entitlements', 'Release.entitlements']:
        path = destination / 'macos/Runner' / name
        data = plistlib.loads(path.read_bytes())
        data['com.apple.security.app-sandbox'] = False
        path.write_bytes(plistlib.dumps(data))
    window = destination / 'macos/Runner/MainFlutterWindow.swift'
    window_source = window.read_text()
    if 'NSSize(width: 1180, height: 900)' not in window_source:
        window_source = window_source.replace(
            'self.setFrame(windowFrame, display: true)',
            'self.setFrame(windowFrame, display: true)\n'
            '    self.setContentSize(NSSize(width: 1180, height: 900))\n'
            '    self.center()')
        window.write_text(window_source)
    subprocess.run([args.flutter, 'pub', 'get'], cwd=destination, check=True)
    marker = destination / '.flipbook-local-fix'
    if args.original_flipbook:
        marker.unlink(missing_ok=True)
    else:
        # 仅修改宿主内的发布包副本，不写全局 pub cache。
        config = json.loads((destination / '.dart_tool/package_config.json').read_text())
        package = next(p for p in config['packages']
                       if p['name'] == 'flutter_realistic_flipbook')
        origin = Path(unquote(urlparse(package['rootUri']).path))
        vendor = destination / 'vendor/flutter_realistic_flipbook'
        vendor.mkdir(parents=True, exist_ok=True)
        shutil.copytree(origin / 'lib', vendor / 'lib', dirs_exist_ok=True)
        for name in ['pubspec.yaml', 'LICENSE']:
            shutil.copyfile(origin / name, vendor / name)
        path = vendor / 'lib/realistic_flipbook.dart'
        text = path.read_text()
        before = '''    _resetNavigationIfStuck();
    if (size == _viewSize) {
      return;
    }
    _viewSize = size;'''
        after = '''    if (size == _viewSize) {
      return;
    }
    _resetNavigationIfStuck();
    _viewSize = size;'''
        if text.count(before) != 1:
            raise RuntimeError('Expected the published 0.1.4 layout reset sequence')
        path.write_text(text.replace(before, after))
        spec.write_text(spec.read_text() + '''dependency_overrides:
  flutter_realistic_flipbook:
    path: vendor/flutter_realistic_flipbook
''')
        subprocess.run([args.flutter, 'pub', 'get', '--offline'], cwd=destination, check=True)
        marker.write_text('0.1.4: reset pending navigation only on layout size changes\n')
    print('LAB_DIRECTORY=' + str(destination))


if __name__ == '__main__':
    main()
