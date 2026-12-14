import 'package:fbooks/application/mansou/mansou_source_administration.dart';

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/sources/source_catalog_registry.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/audiobookshelf_test_server.dart';
import '../support/mansou_fakes.dart';
import '../support/opds_fakes.dart';

void main() {
  test(
    'Mansou administration uses registered HTTP and each connection token',
    () async {
      final tokens = MemoryMansouTokens()
        ..values.addAll({'one': 'token-one', 'two': 'token-two'});
      final enabled = {'one': true, 'two': true};
      final client = MockClient((request) async {
        final id = request.url.pathSegments.first;
        expect(request.headers['Authorization'], 'Bearer token-$id');
        if (request.method == 'PUT') {
          enabled[id] = (jsonDecode(request.body) as Map)['enabled'] as bool;
        }
        final item = {
          'key': 'comic',
          'name': 'Comic',
          'enabled': enabled[id]! ? 1 : 0,
        };
        final Object body = request.url.path.endsWith('/metadata')
            ? [item]
            : request.url.path.endsWith('/novels/sources')
            ? {'sources': []}
            : item;
        return http.Response(jsonEncode(body), 200);
      });
      final container = ProviderContainer(
        overrides: [
          mansouTokenRepositoryProvider.overrideWithValue(tokens),
          mansouHttpClientProvider.overrideWithValue(client),
        ],
      );
      addTearDown(() {
        container.dispose();
        client.close();
      });
      final sources = [
        for (final id in ['one', 'two'])
          LibrarySource(
            id: id,
            name: id,
            kind: LibrarySourceKind.mansou,
            endpoint: Uri.parse('https://server.test/$id/'),
          ),
      ];
      final administration = container.read(mansouSourceAdministrationProvider);
      expect(
        identical(
          administration.client,
          container.read(mansouSourceAdministrationClientProvider),
        ),
        isTrue,
      );
      for (final source in sources) {
        expect(
          await administration.client.list(source, MansouImportCancellation()),
          hasLength(1),
        );
      }
      await administration.setEnabled(
        sources.first,
        [(kind: MansouManagedSourceKind.comic, id: 'comic')],
        false,
        MansouImportCancellation(),
      );
      expect(enabled, {'one': false, 'two': true});
    },
  );

  test('搜索适配器与 SMB 目录客户端隔离，各来源使用独立认证', () async {
    final database = LocalDatabase.forTesting(NativeDatabase.memory());
    final tokens = MemoryMansouTokens()..values['mansou'] = 'mansou-only';
    final audioTokens = MemoryMansouTokens()..values['abs'] = 'abs-only';
    final credentials = FakeOpdsCredentialsRepository()
      ..values['opds'] = const OpdsCredentials(
        username: 'reader',
        password: 'opds-only',
      );
    final requests = <String>[];
    final fixture = AudiobookshelfTestServer();
    final client = MockClient((request) async {
      requests.add(request.url.toString());
      final host = request.url.host;
      final auth = request.headers['Authorization'];
      Object response;
      if (host == 'opds.test') {
        expect(auth, credentials.values['opds']!.authorizationHeader);
        response = {
          'metadata': {'title': 'OPDS'},
          if (request.url.path == '/')
            'links': [
              {'rel': 'search', 'href': '/search{?query}'},
            ]
          else
            'publications': [
              {
                'metadata': {'title': 'OPDS book'},
                'links': [
                  {
                    'rel': 'http://opds-spec.org/acquisition',
                    'href': '/book.epub',
                    'type': 'application/epub+zip',
                  },
                ],
              },
            ],
        };
      } else if (host == 'mansou.test') {
        expect(auth, 'Bearer mansou-only');
        response = request.url.path.endsWith('/sources/installed')
            ? [
                {'key': 'comic', 'name': 'Comics', 'hasSearch': true},
              ]
            : {
                'sources': [
                  {
                    'id': 'novel',
                    'name': 'Novels',
                    'enabled': true,
                    'searchSupported': true,
                    'downloadSupported': true,
                  },
                ],
              };
      } else {
        expect(host, 'abs.test');
        expect(auth, 'Bearer abs-only');
        response = request.url.path.endsWith('/libraries')
            ? {
                'libraries': [
                  {'id': 'library-1', 'name': 'Audio', 'mediaType': 'book'},
                ],
              }
            : request.url.path.endsWith('/search')
            ? {
                'book': [
                  {'libraryItem': fixture.item()},
                ],
              }
            : fixture.item();
      }
      return http.Response(
        jsonEncode(response),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final container = ProviderContainer(
      overrides: [
        localDatabaseProvider.overrideWithValue(database),
        opdsHttpClientProvider.overrideWithValue(client),
        mansouHttpClientProvider.overrideWithValue(client),
        opdsCredentialsRepositoryProvider.overrideWithValue(credentials),
        mansouTokenRepositoryProvider.overrideWithValue(tokens),
        audiobookshelfTokenRepositoryProvider.overrideWithValue(audioTokens),
      ],
    );
    addTearDown(() async {
      container.dispose();
      client.close();
      await database.close();
    });
    final registry =
        container.read(sourceCatalogProvider) as SourceCatalogRegistry;
    // 文件共享只提供分层浏览，不能作为全局搜索目录。
    expect(registry.adapters.keys.toSet(), {
      LibrarySourceKind.local,
      LibrarySourceKind.opds,
      LibrarySourceKind.mansou,
      LibrarySourceKind.audiobookshelf,
      LibrarySourceKind.kavita,
      LibrarySourceKind.plugin,
    });
    expect(
      container.read(remoteFileSourcesProvider(LibrarySourceKind.smb)).client,
      same(container.read(smbClientProvider)),
    );
    expect(container.read(smbCredentialsProvider), isNot(same(tokens)));
    final dav = container.read(
      remoteFileSourcesProvider(LibrarySourceKind.webdav),
    );
    expect(dav.client, same(container.read(webdavClientProvider)));
    expect(
      dav.credentials,
      isNot(same(container.read(smbCredentialsProvider))),
    );
    const local = LibrarySource(
      id: 'local',
      kind: LibrarySourceKind.local,
      name: 'Library',
    );
    final repository = container.read(publicationRepositoryProvider);
    await repository.save(
      Publication(
        id: 'local-book',
        source: local,
        title: 'Original',
        authors: ['Writer'],
        format: PublicationFormat.epub,
        userMetadata: PublicationMetadataOverrides(
          values: {PublicationMetadataField.title: 'Edited title'},
        ),
      ),
    );
    Future<CatalogSearchGroup> search(
      LibrarySource source, [
      String keyword = 'book',
    ]) async =>
        (await registry
                .search(
                  CatalogSearchRequest(source: source, keyword: keyword),
                  MansouImportCancellation(),
                )
                .toList())
            .single;
    final localBook = (await search(local, 'edited')).books.single;
    expect(localBook.title, 'Edited title');
    expect(requests, isEmpty);
    final opds = LibrarySource(
      id: 'opds',
      kind: LibrarySourceKind.opds,
      name: 'OPDS',
      endpoint: Uri.parse('https://opds.test/'),
    );
    expect((await search(opds)).books.single.title, 'OPDS book');
    final mansou = LibrarySource(
      id: 'mansou',
      kind: LibrarySourceKind.mansou,
      name: 'Mansou',
      endpoint: Uri.parse('https://mansou.test/'),
    );
    expect((await registry.sources(mansou)).map((s) => s.key), [
      'comic',
      'novel',
    ]);
    final audio = LibrarySource(
      id: 'abs',
      kind: LibrarySourceKind.audiobookshelf,
      name: 'ABS',
      endpoint: Uri.parse('https://abs.test/'),
    );
    final audioBook = (await search(audio)).books.single;
    expect(audioBook.format, PublicationFormat.audio);
    expect(
      (await registry.details(
        audioBook,
        MansouImportCancellation(),
      )).audioTracks,
      hasLength(2),
    );
    final before = requests.length;
    await expectLater(
      registry.text(audioBook, 'chapter', MansouImportCancellation()),
      throwsUnsupportedError,
    );
    await expectLater(registry.download(localBook), throwsUnsupportedError);
    expect(requests, hasLength(before));
    expect(
      (await repository.listPublications())
          .single
          .userMetadata
          .values[PublicationMetadataField.title],
      'Edited title',
    );
  });
}
