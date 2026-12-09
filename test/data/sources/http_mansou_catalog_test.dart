import 'dart:async';
import 'dart:convert';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/mansou_fakes.dart';

void main() {
  final source = LibrarySource(
    id: 'server',
    kind: LibrarySourceKind.mansou,
    name: 'Server',
    endpoint: Uri.parse('https://server.test/base/'),
  );
  final tokens = MemoryMansouTokens()..values['server'] = 'secret';
  final sourceData = {
    'sources': [
      {
        'id': 'novel',
        'name': '小说源',
        'enabled': true,
        'searchSupported': true,
        'downloadSupported': true,
      },
      {
        'id': 'disabled',
        'name': 'Disabled',
        'enabled': false,
        'searchSupported': true,
        'downloadSupported': true,
      },
    ],
  };
  Map<String, dynamic> event(String name) => {
    'type': 'source',
    'elapsedMs': 1,
    'source': {
      'sourceId': 'novel',
      'sourceName': '小说源',
      'status': 'ok',
      'books': [
        {'bookUrl': 'https://novel.test/book', 'name': name, 'author': '作者'},
      ],
    },
  };

  test(
    'comic aggregate follows server plan, probe intent and skipped sources',
    () async {
      final searched = <String>[];
      var groupActive = false;
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/sources/installed')) {
          return http.Response(
            jsonEncode([
              for (final key in ['normal', 'probe', 'cold', 'excluded'])
                {
                  'key': key,
                  'name': key,
                  'capabilities': {'search': true},
                },
            ]),
            200,
          );
        }
        if (path.endsWith('/novels/sources')) {
          return http.Response('{"sources":[]}', 200);
        }
        if (path.endsWith('/search/plan')) {
          expect(jsonDecode(request.body)['sourceKeys'], [
            'normal',
            'probe',
            'cold',
          ]);
          return http.Response(
            jsonEncode({
              'sources': [
                {
                  'sourceKey': 'normal',
                  'intent': 'normal',
                  'groupKey': 'shared',
                },
                {'sourceKey': 'probe', 'intent': 'probe', 'groupKey': 'shared'},
              ],
              'skipped': [
                {
                  'sourceKey': 'cold',
                  'reason': 'isolated',
                  'cooldownUntil': '2099-01-01T00:00:00Z',
                },
              ],
            }),
            200,
          );
        }
        final key = request.url.pathSegments.last;
        expect(
          groupActive,
          false,
          reason: 'same upstream group must not overlap',
        );
        groupActive = true;
        await Future<void>.delayed(Duration.zero);
        groupActive = false;
        searched.add(key);
        expect(request.url.queryParameters['intent'], key);
        return http.Response('{"comics":[]}', 200);
      });
      addTearDown(client.close);
      final groups = await HttpMansouCatalog(client, tokens)
          .search(
            CatalogSearchRequest(
              keyword: 'book',
              source: source,
              comics: true,
              selectedSources: {'comic:normal', 'comic:probe', 'comic:cold'},
            ),
            MansouImportCancellation(),
          )
          .toList();
      expect(searched, ['normal', 'probe']);
      expect(
        groups.singleWhere((item) => item.label == 'cold').error,
        isA<StateError>(),
      );
    },
  );

  test(
    'plan failure preserves failure without bypassing server scheduling',
    () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/sources/installed')) {
          return http.Response(
            '[{"key":"comic","name":"Comic","hasSearch":true}]',
            200,
          );
        }
        if (request.url.path.endsWith('/novels/sources')) {
          return http.Response('{"sources":[]}', 200);
        }
        expect(request.url.path, endsWith('/search/plan'));
        return http.Response('{}', 503);
      });
      addTearDown(client.close);
      final groups = await HttpMansouCatalog(client, tokens)
          .search(
            CatalogSearchRequest(keyword: 'book', source: source, comics: true),
            MansouImportCancellation(),
          )
          .toList();
      expect(groups.single.error, isA<MansouRequestException>());
    },
  );

  test(
    'query routes preserve URL identities and surface page errors',
    () async {
      final client = MockClient((request) async {
        expect(
          request.url.queryParameters['comicId'],
          'https://upstream.test/a/b?id=1&v=2',
        );
        if (request.url.path.endsWith('/detail')) {
          return http.Response(
            '{"comicId":"https://upstream.test/a/b?id=1&v=2","title":"Book"}',
            200,
          );
        }
        expect(request.url.path, endsWith('/pages'));
        expect(request.url.queryParameters['episodeId'], 'chapter/a?x=1&y=2');
        return http.Response('{}', 422);
      });
      addTearDown(client.close);
      final catalog = HttpMansouCatalog(client, tokens);
      final book = CatalogBook(
        source: source,
        sourceKey: 'comic',
        key: 'https://upstream.test/a/b?id=1&v=2',
        title: 'Book',
        format: PublicationFormat.comicArchive,
      );
      expect(
        (await catalog.details(book, MansouImportCancellation())).key,
        book.key,
      );
      await expectLater(
        catalog.pages(book, 'chapter/a?x=1&y=2', MansouImportCancellation()),
        throwsA(
          isA<MansouRequestException>().having(
            (e) => e.statusCode,
            'status',
            422,
          ),
        ),
      );
    },
  );

  test('partial source scope sends requests only to the chosen internal source', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/sources/installed')) {
        return http.Response(
          '[{"key":"comic","name":"Comic","hasSearch":true}]',
          200,
        );
      }
      if (request.url.path.endsWith('/novels/sources')) {
        return http.Response.bytes(utf8.encode(jsonEncode(sourceData)), 200);
      }
      expect(request.url.path, '/base/api/v1/novels/search');
      expect(jsonDecode(request.body)['sourceIds'], ['novel']);
      return http.Response(
        '${jsonEncode({'type': 'start', 'totalSources': 1})}\n${jsonEncode(event('Scoped'))}\n${jsonEncode({'type': 'complete', 'cancelled': false, 'elapsedMs': 2})}\n',
        200,
        headers: {'content-type': 'application/x-ndjson; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    final groups = await HttpMansouCatalog(client, tokens)
        .search(
          CatalogSearchRequest(
            source: source,
            keyword: 'book',
            selectedSources: {'novel:novel'},
          ),
          MansouImportCancellation(),
        )
        .toList();
    expect(groups.single.books.single.title, 'Scoped');
  });

  test('decodes fragmented UTF-8 NDJSON, ignores heartbeats and preserves source failures', () async {
    final client = MockClient.streaming((request, _) async {
      expect(request.headers['Authorization'], 'Bearer secret');
      if (request.url.path.endsWith('/sources/installed')) {
        return http.StreamedResponse(
          Stream.value(
            utf8.encode('[{"key":"comic","name":"漫画源","hasSearch":true}]'),
          ),
          200,
        );
      }
      if (request.url.path.endsWith('/novels/sources')) {
        return http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode(sourceData))),
          200,
        );
      }
      if (request.url.path.endsWith('/search/plan')) {
        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              '{"sources":[{"sourceKey":"comic","intent":"normal","groupKey":"comic"}],"skipped":[]}',
            ),
          ),
          200,
        );
      }
      if (request.url.path.endsWith('/search/comic')) {
        return http.StreamedResponse(Stream.value(utf8.encode('{}')), 503);
      }
      expect(jsonDecode((request as http.Request).body)['sourceIds'], [
        'novel',
      ]);
      final body = utf8.encode(
        '${jsonEncode({'type': 'start', 'totalSources': 1})}\n\n${jsonEncode(event('测试书'))}\n${jsonEncode({'type': 'complete', 'cancelled': false, 'elapsedMs': 2})}\n',
      );
      return http.StreamedResponse(
        Stream.fromIterable([
          for (final byte in body) [byte],
        ]),
        200,
        headers: {'content-type': 'application/x-ndjson; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    final catalog = HttpMansouCatalog(client, tokens);
    final groups = await catalog
        .search(
          CatalogSearchRequest(keyword: '测试', source: source),
          MansouImportCancellation(),
        )
        .toList();
    expect(groups.where((group) => group.error != null).single.label, '漫画源');
    expect(
      groups.where((group) => group.books.isNotEmpty).single.books.single.title,
      '测试书',
    );
    expect(groups.where((group) => group.books.isNotEmpty).single.next, '2');
  });

  test('disconnected novel stream retains received books and reports failure', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/sources/installed')) {
        return http.Response('[]', 200);
      }
      if (request.url.path.endsWith('/novels/sources')) {
        return http.Response.bytes(utf8.encode(jsonEncode(sourceData)), 200);
      }
      return http.Response(
        '${jsonEncode({'type': 'start', 'totalSources': 1})}\n${jsonEncode(event('Partial'))}\n',
        200,
        headers: {'content-type': 'application/x-ndjson; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    final groups = await HttpMansouCatalog(client, tokens)
        .search(
          CatalogSearchRequest(
            keyword: 'partial',
            source: source,
            novels: true,
          ),
          MansouImportCancellation(),
        )
        .toList();
    expect(groups.first.books.single.title, 'Partial');
    expect(groups.last.error, isA<FormatException>());
  });

  test('comic cursor and IDs are encoded, full chapter body and download request use contract', () async {
    final paths = <Uri>[];
    final client = MockClient((request) async {
      paths.add(request.url);
      if (request.url.path.endsWith('/sources/installed')) {
        return http.Response(
          '[{"key":"comic","name":"Comic","hasSearch":true}]',
          200,
        );
      }
      if (request.url.path.endsWith('/novels/sources')) {
        return http.Response('{"sources":[]}', 200);
      }
      if (request.url.path.endsWith('/search/comic')) {
        expect(request.url.queryParameters['next'], 'cursor&next');
        expect(request.url.queryParameters.containsKey('page'), false);
        return http.Response(
          '{"comics":[{"id":"a/b","title":"Comic"}],"next":"after"}',
          200,
        );
      }
      if (request.url.path.endsWith('/novels/preview')) {
        return http.Response.bytes(
          utf8.encode(jsonEncode({'content': '全文\n第二段'})),
          200,
        );
      }
      if (request.method == 'POST') {
        expect(jsonDecode(request.body)['all'], true);
        return http.Response('{"id":"task"}', 200);
      }
      return http.Response(
        '{"id":"a/b","comicId":"a/b","title":"Comic","chapters":{"ch/1":"One"}}',
        200,
      );
    });
    addTearDown(client.close);
    final catalog = HttpMansouCatalog(client, tokens);
    final group =
        (await catalog
                .search(
                  CatalogSearchRequest(
                    keyword: 'c',
                    source: source,
                    comics: true,
                    sourceKey: 'comic',
                    next: 'cursor:cursor&next',
                  ),
                  MansouImportCancellation(),
                )
                .toList())
            .single;
    expect(group.next, 'cursor:after');
    final details = await catalog.details(
      group.books.single,
      MansouImportCancellation(),
    );
    expect(paths.last.path, '/base/api/v1/comics/comic/detail');
    expect(paths.last.queryParameters['comicId'], 'a/b');
    expect(details.chapters.single.key, 'ch/1');
    final novel = CatalogBook(
      source: source,
      sourceKey: 'novel',
      key: 'https://novel.test/book',
      title: 'Novel',
      format: PublicationFormat.text,
    );
    expect(
      await catalog.text(
        novel,
        'https://novel.test/chapter',
        MansouImportCancellation(),
      ),
      '全文\n第二段',
    );
    expect((await catalog.download(novel)).id, 'task');
  });

  test(
    'novel task cancellation preserves source credentials and task identity',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.method == 'POST') return http.Response('{}', 200);
        return http.Response(
          '[{"id":"own/task ?","status":"cancelled","completed":1,"total":2}]',
          200,
        );
      });
      addTearDown(client.close);
      final catalog = HttpMansouCatalog(client, tokens);
      final book = CatalogBook(
        source: source,
        sourceKey: 'novel',
        key: 'https://novel.test/book',
        title: 'Novel',
        format: PublicationFormat.text,
      );
      const task = MansouDownload(
        id: 'own/task ?',
        title: 'Novel',
        kind: MansouDownloadKind.novel,
      );
      await catalog.controlDownload(book, task, 'cancel');
      expect(
        requests.single.url.toString(),
        'https://server.test/base/api/v1/novels/downloads/own%2Ftask%20%3F/cancel',
      );
      expect(jsonDecode(requests.single.body), isEmpty);
      expect(requests.single.headers['Authorization'], 'Bearer secret');
      final status = await catalog.downloadStatus(book, task);
      expect(status.status, 'cancelled');
      expect(status.fraction, .5);
      expect(requests.last.url.path, '/base/api/v1/novels/downloads');
      expect(requests.last.headers['Authorization'], 'Bearer secret');
    },
  );

  test('server task cancellation errors remain failures', () async {
    final client = MockClient((_) async => http.Response('{}', 404));
    addTearDown(client.close);
    await expectLater(
      HttpMansouCatalog(client, tokens).controlDownload(
        CatalogBook(
          source: source,
          sourceKey: 'novel',
          key: 'https://novel.test/book',
          title: 'Novel',
          format: PublicationFormat.text,
        ),
        const MansouDownload(
          id: 'missing-task',
          title: 'Novel',
          kind: MansouDownloadKind.novel,
        ),
        'cancel',
      ),
      throwsA(
        isA<MansouRequestException>().having(
          (error) => error.statusCode,
          'statusCode',
          404,
        ),
      ),
    );
  });

  test('cancelled request does not send credentials or start IO', () async {
    var requests = 0;
    final client = MockClient((_) async {
      requests++;
      return http.Response('{}', 200);
    });
    addTearDown(client.close);
    final cancellation = MansouImportCancellation()..isCancelled = true;
    await expectLater(
      HttpMansouCatalog(client, tokens).details(
        CatalogBook(
          source: source,
          key: 'book',
          sourceKey: 'comic',
          title: 'Book',
          format: PublicationFormat.comicArchive,
        ),
        cancellation,
      ),
      throwsA(isA<MansouImportCancelled>()),
    );
    expect(requests, 0);
  });
}
