import 'package:fbooks/application/kavita/kavita_credentials.dart';

import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/kavita/kavita_source_manager.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/kavita/http_kavita_client.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/sources/kavita_source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/mansou_fakes.dart';

Map<String, Object?> series(int id, {int library = 1, int format = 3}) => {
  'id': id,
  'libraryId': library,
  'name': 'Book $id',
  'format': format,
};

void main() {
  final source = LibrarySource(
    id: 'kavita:test',
    kind: LibrarySourceKind.kavita,
    name: 'Kavita',
    endpoint: Uri.parse('https://example.com/reader/'),
  );
  late MemoryMansouTokens tokens;
  setUp(() async {
    tokens = MemoryMansouTokens();
    await tokens.save(source.id, bindKavitaToken(source, 'private-auth-key'));
  });

  test('分页名称搜索与书库过滤保留前缀，身份及 URL 不含密钥', () async {
    final requests = <http.Request>[];
    final transport = MockClient((request) async {
      requests.add(request);
      expect(request.headers['x-api-key'], 'private-auth-key');
      expect(request.followRedirects, isFalse);
      if (request.url.path.endsWith('/libraries')) {
        return http.Response('[{"id":1,"name":"Books"}]', 200);
      }
      final body = jsonDecode(request.body) as Map;
      expect(body['sortOptions'], {'sortField': 1, 'isAscending': true});
      return http.Response(
        jsonEncode([series(3), series(4, format: 2)]),
        200,
        headers: {
          'pagination': jsonEncode({
            'currentPage': int.parse(
              request.url.queryParameters['PageNumber']!,
            ),
            'itemsPerPage': 30,
            'totalPages': 2,
          }),
        },
      );
    });
    addTearDown(transport.close);
    final client = HttpKavitaClient(transport, tokens);
    final cancel = MansouImportCancellation();
    expect((await client.libraries(source, cancel)).single.id, '1');
    final page = await client.browse(source, '1', cancel);
    expect(page.next, 2);
    expect(page.books.single.key, '3');
    expect(page.books.single.sourceKey, '1');
    expect(jsonDecode(requests.last.body)['statements'], [
      {'field': 19, 'comparison': 0, 'value': '1'},
    ]);
    final result = await KavitaSourceCatalog(client)
        .search(
          CatalogSearchRequest(
            keyword: '中文 / title',
            source: source,
            next: '2',
          ),
          cancel,
        )
        .single;
    expect(result.next, isNull);
    expect(jsonDecode(requests.last.body)['statements'], [
      {'field': 1, 'comparison': 7, 'value': '中文 / title'},
    ]);
    expect(
      requests.every((r) => r.url.path.startsWith('/reader/api/')),
      isTrue,
    );
    expect(
      requests.every((r) => !r.url.toString().contains('private-auth-key')),
      isTrue,
    );
    expect(
      page.books.single.identity.toString(),
      isNot(contains('private-auth-key')),
    );
  });

  test('详情逐层核对身份，系列无下载入口且原件标题刷新保持', () async {
    var wrong = false;
    var volumeName = 'Volume 1';
    final transport = MockClient((r) async {
      final Object value;
      if (r.url.path.endsWith('/metadata')) {
        value = {
          'seriesId': 3,
          'summary': 'Summary',
          'writers': [
            {'name': 'Author'},
          ],
          'tags': [
            {'title': 'Tag'},
          ],
        };
      } else if (r.url.path.endsWith('/volumes')) {
        value = [
          {
            'id': 7,
            'seriesId': 3,
            'name': volumeName,
            'chapters': [
              {
                'id': 8,
                'volumeId': wrong ? 9 : 7,
                'titleName': 'Chapter 1',
                'files': [
                  {
                    'id': 9,
                    'filePath': '/books/one.epub',
                    'bytes': 100,
                    'format': 3,
                  },
                ],
              },
            ],
          },
        ];
      } else {
        value = series(3);
      }
      return http.Response(jsonEncode(value), 200);
    });
    addTearDown(transport.close);
    final client = HttpKavitaClient(transport, tokens);
    final book = CatalogBook(
      source: source,
      key: '3',
      sourceKey: '1',
      title: 'Book',
      format: PublicationFormat.epub,
    );
    final detail = await client.details(book, MansouImportCancellation());
    expect(detail.authors, ['Author']);
    expect(detail.description, 'Summary');
    expect(detail.chapters.single.key, '8');
    expect(detail.chapters.single.title, 'Volume 1 · Chapter 1');
    expect(detail.acquisitions, isEmpty);
    expect(detail.canReadOnline, isFalse);
    final original = detail.chapters.single.books.single;
    expect(original.title, 'Chapter 1');
    final refreshed = await client.details(
      original,
      MansouImportCancellation(),
    );
    expect(refreshed.title, original.title);
    expect(
      (await client.details(refreshed, MansouImportCancellation())).title,
      original.title,
    );
    for (final sentinel in ['-100000', '100000']) {
      volumeName = sentinel;
      final unnumbered = await client.details(book, MansouImportCancellation());
      expect(unnumbered.chapters.single.title, 'Chapter 1');
      expect(unnumbered.chapters.single.key, '8');
    }
    wrong = true;
    await expectLater(
      client.details(book, MansouImportCancellation()),
      throwsFormatException,
    );
  });

  test('错误认证、重定向与格式错误不暴露响应正文或密钥', () async {
    var status = 401;
    final transport = MockClient(
      (r) async => http.Response(
        'private-response-secret',
        status,
        headers: {'location': 'https://outside.invalid/'},
      ),
    );
    addTearDown(transport.close);
    final client = HttpKavitaClient(transport, tokens);
    for (final code in [401, 403, 302, 500]) {
      status = code;
      await expectLater(
        client.libraries(source, MansouImportCancellation()),
        throwsA(
          isA<KavitaRequestException>()
              .having((e) => e.statusCode, 'status', code)
              .having(
                (e) => e.toString(),
                'safe message',
                isNot(contains('secret')),
              ),
        ),
      );
    }
    status = 200;
    await expectLater(
      client.libraries(source, MansouImportCancellation()),
      throwsA(
        isA<FormatException>().having(
          (e) => e.toString(),
          'safe message',
          isNot(contains('secret')),
        ),
      ),
    );
  });

  test('取消发生在凭据读取或响应之后也不返回陈旧结果', () async {
    final cancel = MansouImportCancellation();
    var sent = 0;
    final transport = MockClient((r) async {
      sent++;
      cancel.isCancelled = true;
      return http.Response('[]', 200);
    });
    addTearDown(transport.close);
    final client = HttpKavitaClient(transport, tokens);
    await expectLater(
      client.libraries(source, cancel),
      throwsA(isA<MansouImportCancelled>()),
    );
    await expectLater(
      client.libraries(source, cancel),
      throwsA(isA<MansouImportCancelled>()),
    );
    expect(sent, 1);
  });

  test('跨书库响应和错误页码拒绝，空过滤页仍保留下一页', () async {
    var wrongLibrary = true;
    final transport = MockClient(
      (r) async => http.Response(
        jsonEncode([
          series(
            1,
            library: wrongLibrary ? 2 : 1,
            format: wrongLibrary ? 3 : 2,
          ),
        ]),
        200,
        headers: {
          'pagination': '{"currentPage":1,"itemsPerPage":30,"totalPages":2}',
        },
      ),
    );
    addTearDown(transport.close);
    final client = HttpKavitaClient(transport, tokens);
    await expectLater(
      client.browse(source, '1', MansouImportCancellation()),
      throwsFormatException,
    );
    wrongLibrary = false;
    final page = await client.browse(source, '1', MansouImportCancellation());
    expect(page.books, isEmpty);
    expect(page.next, 2);
    await expectLater(
      client.browse(source, '1', MansouImportCancellation(), page: 2),
      throwsFormatException,
    );
  });

  test('真实 HTTP 响应体尚未结束时取消会终止读取', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final started = Completer<void>();
    server.listen((request) async {
      request.response.write('[');
      await request.response.flush();
      started.complete();
      // 保持响应体未结束，客户端取消不依赖后续正文到达。
    });
    final transport = http.Client();
    addTearDown(transport.close);
    final local = LibrarySource(
      id: source.id,
      kind: source.kind,
      name: source.name,
      endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
    );
    await tokens.save(local.id, bindKavitaToken(local, 'private-auth-key'));
    final cancellation = MansouImportCancellation();
    final pending = HttpKavitaClient(
      transport,
      tokens,
    ).libraries(local, cancellation);
    final expectation = expectLater(
      pending,
      throwsA(isA<MansouImportCancelled>()),
    );
    await started.future;
    cancellation.isCancelled = true;
    await expectation;
  });

  test('封面认证仅发给规范同源地址，外站与额外参数在 I/O 前拒绝', () async {
    var sent = 0;
    final transport = MockClient((r) async {
      sent++;
      expect(r.headers['x-api-key'], 'private-auth-key');
      return http.Response.bytes([1, 2, 3], 200);
    });
    addTearDown(transport.close);
    final client = HttpKavitaClient(transport, tokens);
    final cover = client.endpoint(source, 'Image/series-cover', {
      'seriesId': '3',
    });
    expect(await client.cover(source, cover, MansouImportCancellation()), [
      1,
      2,
      3,
    ]);
    for (final uri in [
      Uri.parse('https://outside.invalid/api/Image/series-cover?seriesId=3'),
      cover.replace(queryParameters: {'seriesId': '3', 'apiKey': 'bad'}),
    ]) {
      await expectLater(
        client.cover(source, uri, MansouImportCancellation()),
        throwsFormatException,
      );
    }
    expect(sent, 1);
  });

  test('凭据缺失不发送 HTTP；底层连接错误消息脱敏', () async {
    var sent = 0;
    final transport = MockClient((r) async {
      sent++;
      throw http.ClientException('private-key in URL', r.url);
    });
    addTearDown(transport.close);
    final client = HttpKavitaClient(transport, tokens);
    await tokens.save(source.id, null);
    await expectLater(
      client.libraries(source, MansouImportCancellation()),
      throwsA(isA<KavitaRequestException>()),
    );
    expect(sent, 0);
    await tokens.save(source.id, bindKavitaToken(source, 'key'));
    await expectLater(
      client.libraries(source, MansouImportCancellation()),
      throwsA(
        isA<KavitaConnectionException>().having(
          (e) => e.toString(),
          'safe',
          isNot(contains('private-key')),
        ),
      ),
    );
  });

  test('保存与删除失败恢复旧凭据；普通数据库只保存来源信息', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final sources = DriftLibrarySourceRepository(db);
    final books = DriftPublicationRepository(db);
    final manager = KavitaSourceManager(sources, tokens, books);
    final saved = await manager.save(
      'https://example.com/reader/api/',
      'first-key',
    );
    expect(saved.endpoint, source.endpoint);
    await db.customStatement(
      "CREATE TRIGGER fail_save BEFORE INSERT ON stored_library_sources BEGIN SELECT RAISE(ABORT, 'test failure'); END",
    );
    await expectLater(
      manager.save(saved.endpoint.toString(), 'replacement', previous: saved),
      throwsA(anything),
    );
    expect(resolveKavitaToken(saved, await tokens.load(saved.id)), 'first-key');
    await db.customStatement('DROP TRIGGER fail_save');
    await db.customStatement(
      "CREATE TRIGGER fail_delete BEFORE DELETE ON stored_library_sources BEGIN SELECT RAISE(ABORT, 'test failure'); END",
    );
    await expectLater(manager.remove(saved), throwsA(anything));
    expect(resolveKavitaToken(saved, await tokens.load(saved.id)), 'first-key');
    await db.customStatement('DROP TRIGGER fail_delete');
    await expectLater(
      manager.save(saved.endpoint.toString(), 'key'),
      throwsA(isA<KavitaSourceAlreadyExists>()),
    );
    final rows = await db
        .customSelect('SELECT * FROM stored_library_sources')
        .get();
    expect(rows.single.data.toString(), isNot(contains('first-key')));
    await books.save(
      Publication(
        id: 'protected',
        source: saved,
        title: 'Protected',
        format: PublicationFormat.epub,
      ),
    );
    await expectLater(manager.remove(saved), throwsStateError);
    expect(resolveKavitaToken(saved, await tokens.load(saved.id)), 'first-key');
    await books.delete('protected');
    await manager.remove(saved);
    expect(await tokens.load(saved.id), isNull);
  });

  test('地址编辑后旧任务在 HTTP 前拒绝，不把新密钥发给旧服务器', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final manager = KavitaSourceManager(
      DriftLibrarySourceRepository(db),
      tokens,
      DriftPublicationRepository(db),
    );
    final old = await manager.save('https://old.example/reader/', 'old-key');
    final current = await manager.save(
      'https://new.example/reader/',
      'new-key',
      previous: old,
    );
    var requests = 0;
    final transport = MockClient((request) async {
      requests++;
      expect(request.url.host, 'new.example');
      expect(request.headers['x-api-key'], 'new-key');
      return http.Response('[]', 200);
    });
    addTearDown(transport.close);
    final client = HttpKavitaClient(transport, tokens);
    await expectLater(
      client.libraries(old, MansouImportCancellation()),
      throwsA(isA<KavitaRequestException>()),
    );
    await expectLater(
      client.download(
        CatalogBook(
          source: old,
          key: '1:2:3',
          sourceKey: '1',
          title: 'Old task',
          format: PublicationFormat.epub,
        ),
        MansouImportCancellation(),
      ),
      throwsA(isA<KavitaRequestException>()),
    );
    expect(requests, 0);
    expect(
      await client.libraries(current, MansouImportCancellation()),
      isEmpty,
    );
    expect(requests, 1);
  });

  test('旧密钥仅在来源 ID 仍证明原地址时兼容，未知地址不猜测补绑', () async {
    final legacy = LibrarySource(
      id: 'kavita:https://example.com/reader/',
      kind: source.kind,
      name: source.name,
      endpoint: source.endpoint,
    );
    await tokens.save(legacy.id, 'legacy-key');
    var requests = 0;
    final transport = MockClient((request) async {
      requests++;
      expect(request.headers['x-api-key'], 'legacy-key');
      return http.Response('[]', 200);
    });
    addTearDown(transport.close);
    final client = HttpKavitaClient(transport, tokens);
    expect(await client.libraries(legacy, MansouImportCancellation()), isEmpty);
    await tokens.save(source.id, 'legacy-key');
    await expectLater(
      client.libraries(source, MansouImportCancellation()),
      throwsA(isA<KavitaRequestException>()),
    );
    expect(requests, 1);
  });

  test('原件下载的真实响应体未结束时取消会中断连接', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final started = Completer<void>();
    server.listen((request) async {
      request.response.add([1]);
      await request.response.flush();
      started.complete();
    });
    final local = LibrarySource(
      id: 'download',
      kind: source.kind,
      name: source.name,
      endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
    );
    await tokens.save(local.id, bindKavitaToken(local, 'download-key'));
    final transport = http.Client();
    addTearDown(transport.close);
    final cancel = MansouImportCancellation();
    final response = await HttpKavitaClient(transport, tokens).download(
      CatalogBook(
        source: local,
        key: '1:2:3',
        sourceKey: '1',
        title: 'Book',
        format: PublicationFormat.epub,
      ),
      cancel,
    );
    final expectation = expectLater(
      response.bytes.drain<void>(),
      throwsA(isA<MansouImportCancelled>()),
    );
    await started.future;
    cancel.isCancelled = true;
    await expectation;
  });

  test('拒绝 URL 内凭据、查询、片段与越界路径，缺少 Auth Key 不保存', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final sources = DriftLibrarySourceRepository(db);
    final manager = KavitaSourceManager(
      sources,
      tokens,
      DriftPublicationRepository(db),
    );
    for (final value in [
      'https://user:pass@example.com/',
      'https://example.com/?key=secret',
      'https://example.com/#secret',
      'https://example.com/%2e%2e/',
      'https://example.com/a%2fb/',
    ]) {
      await expectLater(manager.save(value, 'key'), throwsFormatException);
    }
    await expectLater(
      manager.save('https://example.com/', ''),
      throwsFormatException,
    );
    expect(await sources.listSources(), isEmpty);
  });
}
