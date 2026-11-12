import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/mansou_fakes.dart';
import '../../../support/source_catalog_fakes.dart';

void main() {
  final source = LibrarySource(
    id: 'server',
    kind: LibrarySourceKind.mansou,
    name: 'Server',
    endpoint: Uri.parse('https://server.test/'),
  );
  final book = CatalogBook(
    source: source,
    sourceKey: 'novel',
    key: 'https://book.test/work',
    title: 'Novel',
    format: PublicationFormat.text,
    chapters: [
      const CatalogChapter(key: 'https://book.test/chapter', title: 'Chapter'),
    ],
  );
  late MemoryMansouPublications publications;
  late FakeSourceCatalog catalog;
  setUp(() {
    publications = MemoryMansouPublications();
    catalog = FakeSourceCatalog();
  });
  tearDown(() => publications.close());

  Future<void> pump(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          publicationRepositoryProvider.overrideWithValue(publications),
          sourceCatalogProvider.overrideWithValue(catalog),
        ],
        child: MaterialApp(
          theme: buildFbooksTheme(Brightness.light),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CatalogBookDetailsPage(book: book),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'adding metadata and starting server download preserve one library identity',
    (tester) async {
      await pump(tester);
      await tester.tap(find.text('加入书库'));
      await tester.pumpAndSettle();
      final id = publications.items.single.id;
      await tester.tap(find.text('服务器下载'));
      await tester.pumpAndSettle();
      expect(publications.items, hasLength(1));
      expect(publications.items.single.id, id);
      expect(
        publications.items.single.assets.where(
          (asset) => asset.kind == PublicationAssetKind.remoteDownload,
        ),
        hasLength(1),
      );
      expect(find.text('服务器下载完成'), findsOneWidget);
      expect(find.text('下载到本机'), findsOneWidget);
      expect(catalog.downloads, 1);
    },
  );

  testWidgets(
    'server pause resume and cancel act on persisted task and stop polling',
    (tester) async {
      catalog.taskStatus = 'paused';
      await pump(tester);
      await tester.tap(find.text('服务器下载'));
      await tester.pumpAndSettle();
      expect(find.text('服务器下载已暂停'), findsOneWidget);
      await tester.tap(find.text('继续服务器下载'));
      await tester.pump();
      await tester.pump();
      final pause = find.text('暂停服务器下载');
      await tester.ensureVisible(pause);
      await tester.tap(pause);
      await tester.pumpAndSettle();
      expect(find.text('服务器下载已暂停'), findsOneWidget);
      await tester.tap(find.text('取消服务器下载'));
      await tester.pumpAndSettle();
      expect(find.text('服务器下载已取消'), findsOneWidget);
      expect(publications.items, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );
}
