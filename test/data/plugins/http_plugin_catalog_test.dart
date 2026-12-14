import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';

import 'dart:async';
import 'dart:convert';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/plugins/plugin_source_manager.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/plugins/http_plugin_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/source_plugin_fixture.dart';
import '../../support/mansou_fakes.dart';
import '../../support/opds_fakes.dart';

void main() {
  final source = pluginSource();
  late FakeLibrarySourceRepository sources;
  late MemoryMansouTokens tokens;
  setUp(() {
    sources = FakeLibrarySourceRepository()..items.add(source);
    tokens = MemoryMansouTokens()
      ..values[pluginCredentialKey(source)] = 'secret';
  });
  HttpPluginCatalog catalog(http.Client client) =>
      HttpPluginCatalog(client, tokens, sources.listSources);
  test('真实定义决定新接口、查询编码、字段映射及分页，CDN 不接收凭据', () async {
    final calls = <http.Request>[];
    final c = catalog(
      MockClient((request) async {
        calls.add(request);
        expect(request.followRedirects, isFalse);
        if (request.url.host == 'cdn.test') {
          expect(request.headers.containsKey('Authorization'), isFalse);
          return http.Response('text', 200);
        }
        expect(request.headers['Authorization'], 'Bearer secret');
        if (request.url.path == '/book') {
          expect(request.url.queryParameters['id'], 'b1');
          return http.Response(
            jsonEncode(pluginEntry(download: 'https://cdn.test/book.txt')),
            200,
          );
        }
        expect(request.url.path, '/search');
        expect(request.url.queryParameters['q'], 'a&x=1');
        return http.Response(
          jsonEncode({
            'items': [pluginEntry()],
            'next': 2,
          }),
          200,
        );
      }),
    );
    final group = await c
        .search(
          CatalogSearchRequest(source: source, keyword: 'a&x=1'),
          MansouImportCancellation(),
        )
        .single;
    expect(group.next, '2');
    expect(group.books.single.title, 'Fixture Book');
    final detail = await c.details(
      group.books.single,
      MansouImportCancellation(),
    );
    expect(detail.acquisitions.single.href.host, 'cdn.test');
    final bytes = await c
        .downloadFile(detail, MansouImportCancellation())
        .expand((b) => b)
        .toList();
    expect(utf8.decode(bytes), 'text');
    expect(calls.length, 4);
  });
  test('重定向、401 和非法响应安全失败，不跟随或输出正文', () async {
    for (final status in [302, 401, 500]) {
      var count = 0;
      final c = catalog(
        MockClient((_) async {
          count++;
          return http.Response(
            'SECRET',
            status,
            headers: {'location': 'https://evil.test/'},
          );
        }),
      );
      await expectLater(
        c.search(
          CatalogSearchRequest(source: source, keyword: ''),
          MansouImportCancellation(),
        ),
        emitsError(
          isA<PluginRequestException>().having(
            (e) => e.status,
            'status',
            status,
          ),
        ),
      );
      expect(count, 1);
    }
    for (final body in [
      'SECRET',
      '{}',
      jsonEncode({
        'items': [pluginEntry(download: 'https://evil.test/book')],
      }),
      jsonEncode({
        'items': [pluginEntry()],
        'next': 1,
      }),
    ]) {
      final c = catalog(MockClient((_) async => http.Response(body, 200)));
      await expectLater(
        c.search(
          CatalogSearchRequest(source: source, keyword: ''),
          MansouImportCancellation(),
        ),
        emitsError(
          isA<FormatException>().having(
            (e) => e.toString(),
            'safe',
            isNot(contains('SECRET')),
          ),
        ),
      );
    }
  });
  test('连接移除／更新、无凭据和预先取消均不发送请求', () async {
    var calls = 0;
    final c = catalog(
      MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }),
    );
    tokens.values.clear();
    await expectLater(
      c.search(
        CatalogSearchRequest(source: source, keyword: ''),
        MansouImportCancellation(),
      ),
      emitsError(isA<PluginRequestException>()),
    );
    sources.items.clear();
    await expectLater(
      c.search(
        CatalogSearchRequest(source: source, keyword: ''),
        MansouImportCancellation(),
      ),
      emitsError(isA<FormatException>()),
    );
    sources.items.add(pluginSource(version: 2));
    await expectLater(
      c.search(
        CatalogSearchRequest(source: source, keyword: ''),
        MansouImportCancellation(),
      ),
      emitsError(isA<FormatException>()),
    );
    sources.items
      ..clear()
      ..add(source);
    tokens.values[pluginCredentialKey(source)] = 'secret';
    final token = MansouImportCancellation()..isCancelled = true;
    await expectLater(
      c.search(CatalogSearchRequest(source: source, keyword: ''), token),
      emitsError(isA<MansouImportCancelled>()),
    );
    expect(calls, 0);
  });
  test('在途取消拒绝迟到的响应，超预算响应拒绝解析', () async {
    final started = Completer<void>(), response = Completer<http.Response>();
    final c = catalog(
      MockClient((_) {
        started.complete();
        return response.future;
      }),
    );
    final token = MansouImportCancellation();
    final future = c
        .search(CatalogSearchRequest(source: source, keyword: ''), token)
        .single;
    final assertion = expectLater(
      future,
      throwsA(isA<MansouImportCancelled>()),
    );
    await started.future;
    token.isCancelled = true;
    response.complete(
      http.Response(
        jsonEncode({
          'items': [pluginEntry()],
        }),
        200,
      ),
    );
    await assertion;
    final large = catalog(
      MockClient((_) async => http.Response(' ' * (2 * 1024 * 1024 + 1), 200)),
    );
    await expectLater(
      large.search(
        CatalogSearchRequest(source: source, keyword: ''),
        MansouImportCancellation(),
      ),
      emitsError(isA<FormatException>()),
    );
  });
  test('分块下载中途取消及长度不完整均失败', () async {
    final noDetails = pluginDefinition()..remove('details');
    final configured = LibrarySource(
      id: source.id,
      kind: source.kind,
      name: source.name,
      endpoint: source.endpoint,
      pluginManifest: jsonEncode(noDetails),
    );
    sources.items
      ..clear()
      ..add(configured);
    tokens.values[pluginCredentialKey(configured)] = 'secret';
    final book = CatalogBook(
      source: configured,
      key: 'b1',
      title: 'Book',
      format: PublicationFormat.text,
      acquisitions: [
        OpdsAcquisition(href: Uri.parse('https://books.test/file')),
      ],
    );
    final incomplete = catalog(
      MockClient.streaming(
        (request, body) async =>
            http.StreamedResponse(Stream.value([1, 2]), 200, contentLength: 9),
      ),
    );
    await expectLater(
      incomplete.downloadFile(book, MansouImportCancellation()),
      emitsInOrder([anything, emitsError(isA<FormatException>())]),
    );
    final token = MansouImportCancellation();
    Stream<List<int>> chunks() async* {
      yield [1];
      token.isCancelled = true;
      yield [2];
    }

    final cancelled = catalog(
      MockClient.streaming(
        (request, body) async => http.StreamedResponse(chunks(), 200),
      ),
    );
    await expectLater(
      cancelled.downloadFile(book, token),
      emitsInOrder([anything, emitsError(isA<MansouImportCancelled>())]),
    );
  });
}
