#!/usr/bin/env python3
"""创建两个唯一禁用测试源，验证正式客户端后清理；不修改既有源。"""
import argparse
import hashlib
import json
import os
import subprocess
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--endpoint', required=True)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--flutter', default='flutter')
    parser.add_argument('--allow-create-test-sources', action='store_true')
    parser.add_argument('--native-platform', choices=['ios', 'android'])
    parser.add_argument('--device')
    parser.add_argument('--app', type=Path)
    parser.add_argument('--run', default='mansou-mobile-20261127-01')
    parser.add_argument('--adb', default='adb')
    parser.add_argument('--reuse-native-root', action='store_true',
                        help='保留原输出，仅复用专用 App 的探针目录并写入本次新测试源配置')
    args = parser.parse_args()
    if not args.allow_create_test_sources:
        parser.error('Explicit --allow-create-test-sources is required')
    if args.native_platform and (not args.device or not args.app):
        parser.error('Native mode requires --device and --app')
    endpoint = args.endpoint.rstrip('/') + '/'
    assert urllib.parse.urlsplit(endpoint).scheme in ['http', 'https']
    args.output.mkdir(parents=True, exist_ok=False)

    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            return None

    opener = urllib.request.build_opener(NoRedirect)
    calls = []

    def call(path, method='GET', body=None):
        req = urllib.request.Request(
            endpoint + 'api/v1/' + path,
            data=None if body is None else json.dumps(body).encode(),
            method=method, headers={'Content-Type': 'application/json'})
        with opener.open(req, timeout=10) as response:
            value = json.load(response)
            calls.append({'method': method, 'path': path, 'status': response.status})
            return value

    def digest(value):
        return hashlib.sha256(json.dumps(value, sort_keys=True).encode()).hexdigest()

    def stable(rows, key):
        return {row[key]: {field: row.get(field) for field in ['name', 'enabled', 'favorite']}
                for row in rows}

    before_novels = call('novels/sources')
    before_comics = call('sources/metadata')
    auth = call('auth/session')
    assert auth['mode'] == 'none', 'This probe cannot acquire credentials or change auth mode'
    nonce = uuid.uuid4().hex
    rules = []
    expected = []
    for i in range(2):
        url = f'https://fbooks-acceptance-{nonce}-{i}.invalid/'
        name = f'Fbooks acceptance {nonce} {i}'
        source_id = 'local:' + hashlib.sha256(url.encode()).hexdigest()[:16]
        assert all(row['id'] != source_id and row.get('url') != url
                   for row in before_novels['sources'])
        expected.append({'id': source_id, 'name': name, 'url': url})
        rules.append({
            'bookSourceName': name, 'bookSourceUrl': url, 'enabled': False,
            'searchUrl': '/search?q={{key}}',
            'ruleSearch': {'bookList': '.book', 'name': 'a@text', 'bookUrl': 'a@href'},
            'ruleToc': {'chapterList': 'a', 'chapterName': 'text', 'chapterUrl': 'href'},
            'ruleContent': {'content': '.content@text'},
        })
    manifest = {'endpoint': endpoint, 'nonce': nonce, 'sources': expected}
    manifest_path = args.output / 'manifest.json'
    manifest_path.write_text(json.dumps(manifest, indent=2) + '\n')
    report = {'endpoint': endpoint, 'authMode': auth['mode'], 'sources': expected,
              'beforeCounts': {'novels': len(before_novels['sources']), 'comics': len(before_comics)},
              'passed': False, 'cleanupPassed': False, 'calls': calls}
    failure = None
    try:
        result = call('novels/sources/import', 'POST', {'sources': rules})
        assert result['importedCount'] == 2 and not result['rejected']
        for item in expected:
            row = next(row for row in result['sources'] if row['name'] == item['name'] and row['url'] == item['url'])
            assert row['name'] == item['name'] and row['url'] == item['url']
            assert all(previous['id'] != row['id'] for previous in before_novels['sources'])
            item['id'] = row['id']
            assert row['enabled'] is False
        manifest_path.write_text(json.dumps(manifest, indent=2) + '\n')
        env = dict(os.environ, FBOOKS_MANSOU_CONTRACT=str(manifest_path.resolve()))
        with (args.output / 'client.log').open('w') as log:
            command = [args.flutter, 'test', 'tool/probe_mansou_live_administration_test.dart']
            if args.native_platform:
                command = ['python3', 'tool/run_library_mobile.py',
                           '--platform', args.native_platform, '--device', args.device,
                           '--app', str(args.app), '--run', args.run, '--adb', args.adb,
                           '--output', str(args.output / 'native'),
                           '--mansou-manifest', str(manifest_path)]
                if args.reuse_native_root:
                    command.append('--resume-initial')
            test = subprocess.run(
                command, env=env, stdout=log, stderr=subprocess.STDOUT,
                timeout=240 if args.native_platform else 60)
        report['clientExitCode'] = test.returncode
        assert test.returncode == 0, 'Live client contract failed; see preserved client.log'
        report['passed'] = True
    except Exception as error:
        failure = error
        report['error'] = str(error)
    finally:
        try:
            current = call('novels/sources')
            own_ids = []
            for item in expected:
                row = next((row for row in current['sources'] if row['name'] == item['name'] and row.get('url') == item['url']), None)
                if row is None:
                    continue
                assert row['name'] == item['name'] and row['url'] == item['url'], 'Cleanup identity changed'
                assert all(previous['id'] != row['id'] for previous in before_novels['sources'])
                raw = call('novels/sources/' + urllib.parse.quote(row['id'], safe='') + '/rule')
                assert raw['bookSourceUrl'] == item['url'] and raw['bookSourceName'] == item['name']
                own_ids.append(row['id'])
            if own_ids:
                call('novels/sources/batch', 'POST', {'ids': own_ids, 'action': 'delete'})
            after_novels = call('novels/sources')
            after_comics = call('sources/metadata')
            assert stable(after_novels['sources'], 'id') == stable(before_novels['sources'], 'id')
            assert stable(after_comics, 'key') == stable(before_comics, 'key')
            report['cleanupPassed'] = True
            report['afterCounts'] = {'novels': len(after_novels['sources']), 'comics': len(after_comics)}
            report['originalNovelStatesSha256'] = digest(stable(before_novels['sources'], 'id'))
            report['originalComicStatesSha256'] = digest(stable(before_comics, 'key'))
        except Exception as error:
            report['cleanupError'] = str(error)
            report['passed'] = False
            failure = failure or error
        (args.output / 'summary.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'passed': report['passed'], 'cleanupPassed': report['cleanupPassed'],
                      'beforeCounts': report['beforeCounts'], 'afterCounts': report.get('afterCounts')}))
    if failure:
        raise failure


if __name__ == '__main__':
    main()
