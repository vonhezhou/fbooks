import 'dart:io';
import 'dart:convert';

import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/plugins/plugin_source_manager.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/plugins/http_plugin_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../support/source_plugin_fixture.dart';
import '../../support/mansou_fakes.dart';
import '../../support/opds_fakes.dart';

void main() {
  test('隔离真实 HTTP 契约：目录、搜索、详情、下载各成功及错误路径', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final calls = <String>[];
    var fail = false;
    server.listen((request) async {
      calls.add(request.uri.path);
      if (request.headers.value('authorization') != 'Bearer fixture-token') {
        request.response.statusCode = 401;
      } else if (fail) {
        request.response.statusCode = 404;
      } else if (request.uri.path == '/files/b1.txt') {
        request.response.write('Owned fixture text.');
      } else if (request.uri.path == '/book') {
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(pluginEntry()));
      } else {
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode({
            'items': [pluginEntry()],
          }),
        );
      }
      await request.response.close();
    });
    final client = http.Client();
    addTearDown(client.close);
    addTearDown(() => server.close(force: true));
    final source = pluginSource(endpoint: 'http://127.0.0.1:${server.port}/');
    final sources = FakeLibrarySourceRepository()..items.add(source);
    final tokens = MemoryMansouTokens()
      ..values[pluginCredentialKey(source)] = 'fixture-token';
    final catalog = HttpPluginCatalog(client, tokens, sources.listSources);
    for (final keyword in ['', 'query']) {
      final books = await catalog
          .search(
            CatalogSearchRequest(source: source, keyword: keyword),
            MansouImportCancellation(),
          )
          .single;
      expect(books.books.single.key, 'b1');
    }
    final book =
        (await catalog
                .search(
                  CatalogSearchRequest(source: source, keyword: ''),
                  MansouImportCancellation(),
                )
                .single)
            .books
            .single;
    expect((await catalog.details(book, MansouImportCancellation())).key, 'b1');
    expect(
      utf8.decode(
        await catalog
            .downloadFile(book, MansouImportCancellation())
            .expand((b) => b)
            .toList(),
      ),
      'Owned fixture text.',
    );
    fail = true;
    for (final keyword in ['', 'query']) {
      await expectLater(
        catalog.search(
          CatalogSearchRequest(source: source, keyword: keyword),
          MansouImportCancellation(),
        ),
        emitsError(isA<PluginRequestException>()),
      );
    }
    await expectLater(
      catalog.details(book, MansouImportCancellation()),
      throwsA(isA<PluginRequestException>()),
    );
    // 下载错误必须来自文件接口，而非重复详情错误。
    fail = false;
    final noDetails = {
      ...pluginDefinition(origin: source.endpoint!.origin),
      'details': null,
    };
    final downloadSource = pluginSource(
      endpoint: source.endpoint.toString(),
      auth: false,
    );
    // 原样保留真实接口身份，使用无详情定义避免以详情404代替文件404。
    final configured = LibrarySource(
      id: downloadSource.id,
      kind: LibrarySourceKind.plugin,
      name: downloadSource.name,
      endpoint: downloadSource.endpoint,
      pluginManifest: jsonEncode(noDetails),
    );
    sources.items
      ..clear()
      ..add(configured);
    tokens.values[pluginCredentialKey(configured)] = 'fixture-token';
    final directBook = CatalogBook(
      source: configured,
      key: book.key,
      title: book.title,
      format: book.format,
      acquisitions: book.acquisitions,
    );
    fail = true;
    await expectLater(
      catalog.downloadFile(directBook, MansouImportCancellation()),
      emitsError(
        isA<PluginRequestException>().having((e) => e.status, 'status', 404),
      ),
    );
    expect(
      calls,
      containsAll(['/catalog', '/search', '/book', '/files/b1.txt']),
    );
  });
}
