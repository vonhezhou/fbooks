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
  test('真实 Provider 装配四类适配器，数据库与三类认证客户端保持隔离', () async {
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
    expect(registry.adapters.keys.toSet(), LibrarySourceKind.values.toSet());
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
