import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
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
import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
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

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool settle = true,
    Brightness brightness = Brightness.light,
    CatalogBook? catalogBook,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          publicationRepositoryProvider.overrideWithValue(publications),
          sourceCatalogProvider.overrideWithValue(catalog),
          catalogLibraryProvider.overrideWithValue(
            CatalogLibrary(publications, catalog: catalog),
          ),
        ],
        child: MaterialApp(
          theme: sourcePreviewTheme(buildFbooksTheme(brightness)),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(
            key: const Key('catalog-details-preview'),
            child: CatalogBookDetailsPage(book: catalogBook ?? book),
          ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  for (final size in [
    const Size(390, 844),
    const Size(800, 1024),
    const Size(1280, 800),
  ]) {
    testWidgets('OPDS acquisition updates its own source details at $size', (
      tester,
    ) async {
      final acquisition = OpdsAcquisition(
        href: Uri.parse('https://books.test/download.epub'),
        mediaType: 'application/epub+zip',
      );
      final opdsSource = LibrarySource(
        id: 'opds',
        kind: LibrarySourceKind.opds,
        name: 'OPDS',
        endpoint: Uri.parse('https://books.test/opds/'),
      );
      final opdsBook = CatalogBook(
        source: opdsSource,
        key: acquisition.href.toString(),
        title: 'Book',
        format: PublicationFormat.epub,
        acquisitions: [acquisition],
      );
      Publication downloaded(String id, LibrarySource source) => Publication(
        id: id,
        title: 'Book',
        source: source,
        format: PublicationFormat.epub,
        assets: [
          PublicationAsset(
            id: '$id:remote',
            publicationId: id,
            kind: PublicationAssetKind.remoteAcquisition,
            location: acquisition.href,
          ),
          PublicationAsset(
            id: '$id:local',
            publicationId: id,
            kind: PublicationAssetKind.managedFile,
            location: Uri.file('/managed/$id.epub'),
          ),
        ],
      );

      await pump(tester, size: size, catalogBook: opdsBook);
      await publications.save(downloaded('other', source));
      await tester.pumpAndSettle();
      expect(find.text('尚未下载'), findsOneWidget);
      expect(find.text('加入书库'), findsOneWidget);

      await publications.save(downloaded('matched', opdsSource));
      await tester.pumpAndSettle();
      expect(find.text('已下载'), findsOneWidget);
      expect(find.text('加入书库'), findsNothing);
      expect(find.text('下载到本机'), findsNothing);
      expect(find.text('查看书库作品'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await captureSourcePreview(
        tester,
        const Key('catalog-details-preview'),
        '/tmp/fbooks-opds-downloaded-${size.width.toInt()}.png',
      );
    });

    testWidgets('details loading keeps controls separate at $size', (
      tester,
    ) async {
      final details = Completer<CatalogBook>();
      catalog.onDetails = (_) => details.future;
      await pump(
        tester,
        size: size,
        settle: false,
        brightness: Brightness.dark,
      );

      final actions = tester.getRect(find.byType(Wrap));
      final progress = tester.getRect(find.byType(LinearProgressIndicator));
      final heading = tester.getRect(find.text('章节'));
      expect(progress.top - actions.bottom, greaterThanOrEqualTo(16));
      expect(heading.top - progress.bottom, greaterThanOrEqualTo(16));
      expect(progress.left, actions.left);
      expect(progress.right, actions.right);
      expect(tester.takeException(), isNull);

      await captureSourcePreview(
        tester,
        const Key('catalog-details-preview'),
        '/tmp/fbooks-details-loading-${size.width.toInt()}.png',
      );

      details.complete(book);
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(tester.getRect(find.byType(ListTile)).left, heading.left);
      expect(tester.takeException(), isNull);
      await captureSourcePreview(
        tester,
        const Key('catalog-details-preview'),
        '/tmp/fbooks-details-loaded-${size.width.toInt()}.png',
      );
    });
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

  for (final size in const [Size(390, 844), Size(800, 1000), Size(1280, 900)]) {
    testWidgets(
      'server cancellation is terminal and a fresh download preserves the book at ${size.width}',
      (tester) async {
        catalog.taskStatus = 'paused';
        await pump(tester, size: size);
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
        expect(find.text('继续服务器下载'), findsNothing);
        expect(publications.items, hasLength(1));
        final id = publications.items.single.id;
        await captureSourcePreview(
          tester,
          const Key('catalog-details-preview'),
          '/tmp/fbooks-details-cancelled-${size.width.toInt()}.png',
        );
        catalog.taskStatus = 'completed';
        final download = find.text('服务器下载');
        await tester.ensureVisible(download);
        await tester.tap(download);
        await tester.pumpAndSettle();
        expect(catalog.downloads, 2);
        expect(publications.items, hasLength(1));
        expect(publications.items.single.id, id);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
