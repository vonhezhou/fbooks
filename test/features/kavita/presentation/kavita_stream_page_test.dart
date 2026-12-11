import 'dart:convert';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/kavita/kavita_credentials.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/kavita/http_kavita_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../support/mansou_fakes.dart';

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('页流位置、继续阅读和整本下载入口独立，加入书库不存密钥 $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final source = LibrarySource(
        id: 'kavita-ui',
        kind: LibrarySourceKind.kavita,
        name: 'Test',
        endpoint: Uri.parse('https://example.com/'),
      );
      final tokens = MemoryMansouTokens();
      await tokens.save(source.id, bindKavitaToken(source, 'ui-fixture-key'));
      final books = MemoryMansouPublications();
      addTearDown(books.close);
      final transport = MockClient((r) async {
        if (r.url.path.endsWith('/series-cover')) return http.Response('', 404);
        if (r.url.path.contains('/opds/')) {
          return http.Response(
            '''<feed xmlns="http://www.w3.org/2005/Atom" xmlns:p="http://vaemendis.net/opds-pse/ns"><entry><id>4</id><title>◑ Series</title><link rel="http://vaemendis.net/opds-pse/stream" type="image/jpeg" p:count="2" p:lastRead="1" href="/api/opds/ui-fixture-key/image?libraryId=2&amp;seriesId=1&amp;volumeId=3&amp;chapterId=4&amp;pageNumber={pageNumber}"/></entry></feed>''',
            200,
            headers: {'content-type': 'application/atom+xml; charset=utf-8'},
          );
        }
        if (r.url.path.endsWith('/metadata')) {
          return http.Response('{"seriesId":1}', 200);
        }
        if (r.url.path.endsWith('/volumes')) {
          return http.Response(
            jsonEncode([
              {
                'id': 3,
                'seriesId': 1,
                'name': '1',
                'chapters': [
                  {
                    'id': 4,
                    'volumeId': 3,
                    'titleName': 'Volume',
                    'pages': 2,
                    'files': [
                      {
                        'id': 5,
                        'filePath': '/one.cbz',
                        'format': 1,
                        'bytes': 123,
                        'pages': 2,
                      },
                    ],
                  },
                ],
              },
            ]),
            200,
          );
        }
        return http.Response(
          '{"id":1,"libraryId":2,"name":"Series","format":1}',
          200,
        );
      });
      addTearDown(transport.close);
      final client = HttpKavitaClient(transport, tokens);
      final seed = CatalogBook(
        source: source,
        key: '1:4:5',
        sourceKey: '2',
        title: 'Volume',
        format: PublicationFormat.comicArchive,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            publicationRepositoryProvider.overrideWithValue(books),
            kavitaClientProvider.overrideWithValue(client),
            catalogLibraryProvider.overrideWithValue(CatalogLibrary(books)),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: CatalogBookDetailsPage(book: seed),
          ),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('◑ Volume'), findsOneWidget);
      expect(find.text('Online pages: 2 · Server position: 2'), findsOneWidget);
      expect(find.text('Continue reading'), findsOneWidget);
      expect(find.text('Download and read'), findsOneWidget);
      expect(find.text('Download to device'), findsOneWidget);
      expect(find.text('Server download'), findsNothing);
      await tester.runAsync(() async {
        await tester.tap(find.text('Add to library'));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      final saved = (await books.listPublications()).single;
      expect(
        saved.assets.where((a) => a.kind == PublicationAssetKind.remoteContent),
        hasLength(1),
      );
      expect(
        saved.assets.every(
          (a) => !a.location.toString().contains('ui-fixture-key'),
        ),
        isTrue,
      );
      expect(saved.assets.any((a) => a.kind.isReadableLocalFile), isFalse);
      expect(tester.takeException(), isNull);
    });
  }
}
