import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/data/webdav/webdav_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String row(String href, {bool folder = false, int status = 200}) =>
    '''
<d:response><d:href>$href</d:href><d:propstat><d:prop>
<d:resourcetype>${folder ? '<d:collection/>' : ''}</d:resourcetype>
<d:getcontentlength>3</d:getcontentlength><d:getetag>"abc"</d:getetag>
</d:prop><d:status>HTTP/1.1 $status Result</d:status></d:propstat></d:response>''';

void main() {
  final root = webdavEndpoint('https://example.org:9443/a%20b');
  final login = RemoteFileLogin('reader', 'example:password');
  final entry = RemoteFileEntry(['file.txt'], size: 3, etag: '"abc"');
  late MansouImportCancellation token;
  late File file;
  setUp(() async {
    token = MansouImportCancellation();
    final dir = await Directory.systemTemp.createTemp('dav-test');
    addTearDown(() => dir.delete(recursive: true));
    file = File('${dir.path}/out');
  });
  Future<void> read(WebdavClient client) =>
      client.download(root, login, entry, file.path, token, (_) {});
  test(
    'range requires a strong validator and exact partial response',
    () async {
      var calls = 0;
      var status = 206;
      var bytes = [2, 3];
      final headers = {'etag': '"abc"', 'content-range': 'bytes 1-2/3'};
      final client = WebdavClient(
        MockClient((request) async {
          calls++;
          expect(request.headers['range'], 'bytes=1-2');
          expect(request.headers['if-match'], '"abc"');
          expect(request.headers['accept-encoding'], 'identity');
          return http.Response.bytes(bytes, status, headers: headers);
        }),
      );
      Future<List<int>> range() =>
          client.readRange(root, login, entry, 1, 2, token);
      for (final tag in [null, 'W/"abc"', '*']) {
        await expectLater(
          client.readRange(
            root,
            login,
            RemoteFileEntry(['a.cbz'], size: 3, etag: tag),
            1,
            2,
            token,
          ),
          throwsA(RemoteFileFailure.invalidFile),
        );
      }
      await expectLater(
        client.readRange(root, login, entry, 2, 2, token),
        throwsA(RemoteFileFailure.invalidFile),
      );
      expect(calls, 0);
      expect(await range(), [2, 3]);
      status = 200;
      await expectLater(range(), throwsA(RemoteFileFailure.invalidFile));
      status = 412;
      await expectLater(range(), throwsA(RemoteFileFailure.changed));
      status = 206;
      for (final field in ['content-range', 'etag', 'content-encoding']) {
        final old = headers[field];
        headers[field] = 'other';
        await expectLater(range(), throwsA(RemoteFileFailure.changed));
        if (old == null) {
          headers.remove(field);
        } else {
          headers[field] = old;
        }
      }
      bytes = [2];
      await expectLater(range(), throwsA(RemoteFileFailure.changed));
      token.isCancelled = true;
      await expectLater(range(), throwsA(isA<MansouImportCancelled>()));
    },
  );
  test('only canonical HTTPS folders without credentials or traversal', () {
    expect(
      webdavEndpoint('https://example.org').toString(),
      'https://example.org/',
    );
    for (final address in [
      'http://example.org',
      'https://x:p@example.org',
      'https://example.org/a?key=x',
      'https://example.org/a#x',
      'https://example.org/a%2Fb',
      'https://example.org/%2e./x',
      'https://example.org/a//b',
    ]) {
      expect(
        () => webdavEndpoint(address),
        throwsFormatException,
        reason: address,
      );
    }
  });
  test('Depth 1 only accepts successful children and preserves encoded names for GET', () async {
    final client = WebdavClient(
      MockClient((r) async {
        expect(r.followRedirects, isFalse);
        expect(
          r.headers['authorization'],
          'Basic ${base64.encode(utf8.encode("reader:example:password"))}',
        );
        if (r.method == 'PROPFIND') {
          expect(r.url.toString(), 'https://example.org:9443/a%20b/dir/');
          expect(r.headers['depth'], '1');
          expect(r.body, contains('getetag'));
          return http.Response('''<d:multistatus xmlns:d="DAV:">
       ${row('/a%20b/dir/', folder: true)}${row('sub/', folder: true)}
       ${row('https://example.org:9443/a%20b/dir/%E4%B9%A6%20%23%25.txt')}
       ${row('https://other.example/a%20b/dir/name.txt')}${row('../secret.txt')}
       ${row('/a%20b/dir/sub/x.txt')}${row('x%2fy.txt')}${row('ignored.exe')}
       ${row('denied.txt', status: 403)}${row('x.txt?token=a')}
       </d:multistatus>''', 207);
        }
        expect(r.method, 'GET');
        expect(
          r.url.toString(),
          'https://example.org:9443/a%20b/dir/%E4%B9%A6%20%23%25.txt',
        );
        expect(r.headers['if-match'], '"abc"');
        return http.Response('abc', 200);
      }),
    );
    final entries = await client.list(root, login, ['dir'], token);
    expect(entries.map((e) => e.name), ['sub', '书 #%.txt']);
    await client.download(root, login, entries.last, file.path, token, (_) {});
    expect(await file.readAsString(), 'abc');
  });
  test(
    'rejects redirects, denied access and stale downloads before writing',
    () async {
      for (final e in {
        302: RemoteFileFailure.unavailable,
        401: RemoteFileFailure.credentials,
        403: RemoteFileFailure.credentials,
        404: RemoteFileFailure.changed,
        412: RemoteFileFailure.changed,
        206: RemoteFileFailure.unavailable,
      }.entries) {
        final client = WebdavClient(
          MockClient(
            (r) async => http.Response(
              '',
              e.key,
              headers: {'location': 'https://other.example/'},
            ),
          ),
        );
        await expectLater(read(client), throwsA(e.value));
      }
      expect(await file.exists(), isFalse);
    },
  );
  test('rejects truncated bodies and changed entity tags', () async {
    for (final response in [
      http.Response('a', 200),
      http.Response('abc', 200, headers: {'etag': '"new"'}),
    ]) {
      await expectLater(
        read(WebdavClient(MockClient((_) async => response))),
        throwsA(RemoteFileFailure.changed),
      );
    }
  });
  test(
    'cancellation on progress prevents a successful download result',
    () async {
      final client = WebdavClient(
        MockClient((_) async => http.Response('abc', 200)),
      );
      await expectLater(
        client.download(
          root,
          login,
          entry,
          file.path,
          token,
          (_) => token.isCancelled = true,
        ),
        throwsA(isA<MansouImportCancelled>()),
      );
    },
  );
  test(
    'malformed or unrelated multi-status cannot pass the connection test',
    () async {
      for (final body in [
        '<bad',
        '<multistatus/>',
        '<multistatus xmlns="DAV:"/>',
        '<!DOCTYPE d><multistatus xmlns="DAV:"/>',
      ]) {
        final client = WebdavClient(
          MockClient((_) async => http.Response(body, 207)),
        );
        await expectLater(
          client.list(root, login, [], token),
          throwsA(RemoteFileFailure.unavailable),
        );
      }
    },
  );
}
