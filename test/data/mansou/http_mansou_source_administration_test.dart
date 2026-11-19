import 'dart:io';
import 'dart:convert';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/data/mansou/http_mansou_source_administration.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/mansou_fakes.dart';

void main() {
  final source = LibrarySource(
    id: 'private-server',
    kind: LibrarySourceKind.mansou,
    name: 'Server',
    endpoint: Uri.parse('https://server.test/prefix/'),
  );
  Map<String, Object?> comic(
    String id, {
    bool enabled = false,
    bool favorite = false,
  }) => {
    'key': id,
    'name': id,
    'enabled': enabled ? 1 : 0,
    'favorite': favorite,
    'version': '1.2',
    'health': {'status': 'restricted'},
  };
  Map<String, Object?> novel(
    String id, {
    bool enabled = false,
    bool favorite = false,
  }) => {
    'id': id,
    'name': id,
    'enabled': enabled,
    'favorite': favorite,
    'groupId': 'subscription',
    'searchSupported': false,
    'downloadSupported': false,
    'quality': {'state': 'isolated', 'score': 0},
  };
  late MemoryMansouTokens tokens;
  setUp(() {
    tokens = MemoryMansouTokens()..values[source.id] = 'private-token';
  });

  test(
    'isolated HTTP server commits changes and preserves partial retry targets',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final network = http.Client();
      addTearDown(() async {
        network.close();
        await server.close(force: true);
      });
      final comics = [comic('one', enabled: true), comic('two', enabled: true)];
      final novels = [
        novel('novel-one', enabled: true),
        novel('novel-two', enabled: true),
      ];
      var failSecond = true;
      var writes = 0;
      server.listen((request) async {
        try {
          if (request.headers.value(HttpHeaders.authorizationHeader) !=
              'Bearer private-token') {
            request.response.statusCode = 401;
            return;
          }
          final path = request.uri.path;
          Object result;
          if (request.method == 'GET') {
            result = path.endsWith('/metadata') ? comics : {'sources': novels};
          } else {
            writes++;
            final body =
                jsonDecode(await utf8.decoder.bind(request).join()) as Map;
            if (path.endsWith('/batch')) {
              final ids = (body['ids'] as List).cast<String>();
              for (final row in novels.where(
                (row) => ids.contains(row['id']),
              )) {
                row['enabled'] = body['action'] == 'enable';
              }
              result = {'sources': novels};
            } else {
              final segments = request.uri.pathSegments;
              final favorite = segments.last == 'favorite';
              final id =
                  segments[segments.length -
                      (favorite || !path.contains('/novels/') ? 2 : 1)];
              if (id == 'two' && failSecond) {
                request.response.statusCode = 503;
                return;
              }
              if (path.contains('/novels/')) {
                novels.firstWhere((row) => row['id'] == id)[favorite
                        ? 'favorite'
                        : 'enabled'] =
                    body[favorite ? 'favorite' : 'enabled'];
                result = {'sources': novels};
              } else {
                final row = comics.firstWhere((row) => row['key'] == id);
                row[favorite ? 'favorite' : 'enabled'] = favorite
                    ? body['favorite']
                    : body['enabled'] == true
                    ? 1
                    : 0;
                result = row;
              }
            }
          }
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode(result));
        } finally {
          await request.response.close();
        }
      });
      final local = LibrarySource(
        id: source.id,
        name: 'Isolated HTTP service',
        kind: LibrarySourceKind.mansou,
        endpoint: Uri.parse('http://127.0.0.1:${server.port}/'),
      );
      final client = HttpMansouSourceAdministration(
        HttpMansouCatalog(network, tokens),
      );
      final before = await client.list(local, MansouImportCancellation());
      expect(before, hasLength(4));
      final result = await MansouSourceAdministration(client).setEnabled(
        local,
        before.map((item) => item.key),
        false,
        MansouImportCancellation(),
      );
      expect(result.succeeded, hasLength(3));
      expect(result.failed.keys.single.id, 'two');
      expect(writes, 3);
      failSecond = false;
      final retried = await MansouSourceAdministration(client).setEnabled(
        local,
        result.failed.keys,
        false,
        MansouImportCancellation(),
      );
      expect(retried.failed, isEmpty);
      expect(writes, 4);
      final after = await client.list(local, MansouImportCancellation());
      expect(after.every((item) => !item.enabled), isTrue);
      await client.setFavorite(
        local,
        after.last.key,
        true,
        MansouImportCancellation(),
      );
      expect(
        (await client.list(local, MansouImportCancellation())).last.favorite,
        isTrue,
      );
      // Another client changes the server; a fresh read reflects that state.
      comics.first['enabled'] = 1;
      expect(
        (await client.list(local, MansouImportCancellation())).first.enabled,
        isTrue,
      );
      tokens.values[source.id] = 'expired';
      await expectLater(
        client.list(local, MansouImportCancellation()),
        throwsA(isA<MansouRequestException>()),
      );
      expect(writes, 5);
    },
  );

  test('complete metadata retains disabled and limited sources with isolated credentials', () async {
    final client = HttpMansouSourceAdministration(
      HttpMansouCatalog(
        MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer private-token');
          expect(request.url.path, startsWith('/prefix/api/v1/'));
          return http.Response(
            jsonEncode(
              request.url.path.endsWith('metadata')
                  ? [comic('disabled')]
                  : {
                      'sources': [novel('limited')],
                      'subscriptions': [
                        {'id': 'subscription', 'name': 'My rules'},
                      ],
                    },
            ),
            200,
          );
        }),
        tokens,
      ),
    );
    final items = await client.list(source, MansouImportCancellation());
    expect(items, hasLength(2));
    expect(items.every((item) => !item.enabled), isTrue);
    expect(items.first.health, MansouSourceHealth.restricted);
    expect(items.last.health, MansouSourceHealth.unknown);
    expect(items.last.quality, 'isolated');
    expect(items.last.subscription, 'My rules');
    expect(items.last.downloadSupported, isFalse);
  });

  test(
    'PUT operations encode source keys and verify returned explicit flags',
    () async {
      final paths = <String>[];
      final client = HttpMansouSourceAdministration(
        HttpMansouCatalog(
          MockClient((request) async {
            paths.add(request.url.toString());
            expect(request.method, 'PUT');
            final body = jsonDecode(request.body) as Map;
            if (request.url.path.contains('/novels/')) {
              return http.Response(
                jsonEncode({
                  'sources': [
                    novel(
                      'a/b',
                      enabled: body['enabled'] == true,
                      favorite: body['favorite'] == true,
                    ),
                  ],
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode(
                comic(
                  'a/b',
                  enabled: body['enabled'] == true,
                  favorite: body['favorite'] == true,
                ),
              ),
              200,
            );
          }),
          tokens,
        ),
      );
      for (final kind in MansouManagedSourceKind.values) {
        final key = (kind: kind, id: 'a/b');
        await client.setEnabled(
          source,
          [key],
          true,
          MansouImportCancellation(),
        );
        await client.setFavorite(source, key, true, MansouImportCancellation());
      }
      expect(paths.every((path) => path.contains('a%2Fb')), isTrue);
      expect(paths, hasLength(4));
    },
  );

  test('novel bulk enable uses one transaction endpoint and verifies every identity', () async {
    final client = HttpMansouSourceAdministration(
      HttpMansouCatalog(
        MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/prefix/api/v1/novels/sources/batch');
          expect(jsonDecode(request.body), {
            'ids': ['one', 'two'],
            'action': 'disable',
          });
          return http.Response(
            jsonEncode({
              'sources': [novel('one'), novel('two')],
            }),
            200,
          );
        }),
        tokens,
      ),
    );
    await client.setEnabled(
      source,
      [
        for (final id in ['one', 'two'])
          (kind: MansouManagedSourceKind.novel, id: id),
      ],
      false,
      MansouImportCancellation(),
    );
  });

  test('authentication failures expose only HTTP status and missing state fails safely', () async {
    var status = 401;
    final client = HttpMansouSourceAdministration(
      HttpMansouCatalog(
        MockClient(
          (request) async => http.Response(
            status == 401 ? 'private-token and cookie' : '{}',
            status,
          ),
        ),
        tokens,
      ),
    );
    final key = (kind: MansouManagedSourceKind.comic, id: 'one');
    await expectLater(
      client.setFavorite(source, key, true, MansouImportCancellation()),
      throwsA(
        isA<MansouRequestException>().having(
          (e) => e.toString(),
          'safe message',
          isNot(contains('private-token')),
        ),
      ),
    );
    status = 200;
    await expectLater(
      client.setEnabled(source, [key], true, MansouImportCancellation()),
      throwsFormatException,
    );
  });

  test('wrong source and cancellation fail before HTTP; late list results are rejected', () async {
    var requests = 0;
    final cancellation = MansouImportCancellation();
    final client = HttpMansouSourceAdministration(
      HttpMansouCatalog(
        MockClient((request) async {
          requests++;
          cancellation.isCancelled = true;
          return http.Response(
            jsonEncode(
              request.url.path.endsWith('metadata') ? [] : {'sources': []},
            ),
            200,
          );
        }),
        tokens,
      ),
    );
    await expectLater(
      client.list(
        const LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        MansouImportCancellation(),
      ),
      throwsArgumentError,
    );
    await expectLater(
      client.list(source, MansouImportCancellation()..isCancelled = true),
      throwsA(isA<MansouImportCancelled>()),
    );
    expect(requests, 0);
    await expectLater(
      client.list(source, cancellation),
      throwsA(isA<MansouImportCancelled>()),
    );
  });
}
