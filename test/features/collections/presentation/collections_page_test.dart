import 'package:fbooks/l10n/app_localizations.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/collection/book_collection_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/features/collections/presentation/collections_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('fits collection columns to the available content width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 840);
    await tester.binding.setSurfaceSize(const Size(1280, 840));
    addTearDown(() async {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.binding.setSurfaceSize(null);
    });
    final collections = List.generate(
      8,
      (index) => BookCollection(
        id: 'collection-$index',
        name: 'Collection $index',
        kind: BookCollectionKind.custom,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          publicationRepositoryProvider.overrideWithValue(
            const _PublicationRepository([]),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            _BookCollectionRepository(const {}, collections: collections),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: CollectionsPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final wide = tester.widget<SliverGrid>(find.byType(SliverGrid));
    expect(
      (wide.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      5,
    );
    expect(tester.takeException(), isNull);
    final heading = find.byKey(const Key('collection-overview-heading'));
    final systemCollection = find.byKey(
      Key('system-collection-${SystemBookCollections.readLater}'),
    );
    final firstCard = find.byKey(const Key('collection-card-collection-0'));
    expect(tester.getRect(heading).left, 24);
    expect(tester.getRect(heading).right, 1256);
    expect(tester.getRect(systemCollection).left, 24);
    expect(tester.getRect(systemCollection).right, 1256);
    expect(tester.getRect(firstCard).left, 24);

    tester.view.physicalSize = const Size(390, 840);
    await tester.binding.setSurfaceSize(const Size(390, 840));
    await tester.pumpAndSettle();
    final narrow = tester.widget<SliverGrid>(find.byType(SliverGrid));
    expect(
      (narrow.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      2,
    );
    expect(find.byTooltip('New collection'), findsOneWidget);
    expect(tester.getRect(heading).left, 16);
    expect(tester.getRect(heading).right, 374);
    expect(tester.getRect(systemCollection).left, 16);
    expect(tester.getRect(firstCard).left, 16);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adapts the collection hero to desktop and compact windows', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 840);
    await tester.binding.setSurfaceSize(const Size(1280, 840));
    addTearDown(() async {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.binding.setSurfaceSize(null);
    });
    final collection = BookCollection(
      id: 'weekend-reads',
      name: 'Weekend reads',
      kind: BookCollectionKind.custom,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    final book = Publication(
      id: 'bobby',
      source: LibrarySource(
        id: 'local-library',
        kind: LibrarySourceKind.local,
        name: 'Local library',
      ),
      title: 'Bobby Make-Believe',
      coverUri: Uri.parse('file:///missing-test-cover.jpg'),
      format: PublicationFormat.comicArchive,
    );
    final anotherBook = Publication(
      id: 'alpha',
      source: book.source,
      title: 'Alpha',
      format: PublicationFormat.text,
      coverUri: Uri.parse('file:///another-missing-test-cover.jpg'),
    );
    final withoutCover = Publication(
      id: 'without-cover',
      source: book.source,
      title: 'Without cover',
      format: PublicationFormat.text,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          publicationRepositoryProvider.overrideWithValue(
            _PublicationRepository([anotherBook, book, withoutCover]),
          ),
          bookCollectionRepositoryProvider.overrideWithValue(
            const _BookCollectionRepository({
              'weekend-reads': ['without-cover', 'bobby', 'alpha'],
            }),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BookCollectionDetailPage(collection: collection),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('collection-detail-desktop-content')),
      findsOneWidget,
    );
    expect(find.text('Bobby Make-Believe'), findsOneWidget);
    expect(find.text('Start reading'), findsOneWidget);
    expect(
      find.byKey(const Key('collection-cover-book-weekend-reads-bobby')),
      findsNWidgets(2),
    );
    expect(find.textContaining('Created'), findsOneWidget);
    final start = tester.getRect(
      find.widgetWithText(FilledButton, 'Start reading'),
    );
    final select = tester.getRect(find.byTooltip('Select books'));
    expect(select.left, greaterThan(start.right));
    expect(select.center.dy, start.center.dy);
    expect(
      find.descendant(
        of: find.byType(SliverAppBar),
        matching: find.byType(IconButton),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    final desktopContent = find.byKey(
      const Key('collection-detail-desktop-content'),
    );
    final desktopHero = find
        .descendant(of: desktopContent, matching: find.byType(LayoutBuilder))
        .first;
    final bookCard = find.byKey(const Key('collection-book-alpha'));
    expect(tester.getRect(desktopHero).left, 24);
    expect(tester.getRect(desktopHero).right, 1256);
    expect(tester.getRect(bookCard).left, 24);
    expect(tester.getRect(bookCard).width, greaterThanOrEqualTo(150));
    await tester.tap(find.byTooltip('Descending'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('collection-cover-book-weekend-reads-bobby')),
      findsNWidgets(2),
    );
    await tester.tap(find.byTooltip('Ascending'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Show list'));
    await tester.pumpAndSettle();
    final bookRow = find.ancestor(
      of: find.text('Bobby Make-Believe'),
      matching: find.byType(ListTile),
    );
    expect(tester.getRect(bookRow).left, 24);
    expect(tester.getRect(bookRow).right, 1256);
    await tester.tap(find.byTooltip('Show cards'));
    await tester.pumpAndSettle();

    for (final width in [1024.0, 800.0, 390.0]) {
      tester.view.physicalSize = Size(width, 840);
      await tester.binding.setSurfaceSize(Size(width, 840));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('collection-detail-desktop-content')),
        findsNothing,
      );
      expect(find.text('Start reading'), findsOneWidget);
      expect(find.byTooltip('Select books'), findsOneWidget);
      expect(find.byTooltip('Add books'), findsOneWidget);
      final compactHero = find
          .descendant(
            of: find.byKey(const Key('collection-detail-compact-content')),
            matching: find.byType(LayoutBuilder),
          )
          .first;
      expect(tester.getRect(compactHero).left, 16);
      expect(tester.getRect(compactHero).right, width - 16);
      expect(tester.getRect(bookCard).left, 16);
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets(
    'system collections hide epoch dates and keep all controls usable',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            publicationRepositoryProvider.overrideWithValue(
              const _PublicationRepository([]),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(
              const _BookCollectionRepository({}),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BookCollectionDetailPage(
              collection: SystemBookCollections.all.first,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No books'), findsOneWidget);
      expect(find.textContaining('1970'), findsNothing);
      expect(find.textContaining('Created'), findsNothing);
      await tester.tap(find.byTooltip('Select books'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Done selecting'), findsOneWidget);
      expect(find.text('Select all'), findsOneWidget);
      await tester.tap(find.byTooltip('Done selecting'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Sort books'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Author'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}

class _PublicationRepository implements PublicationRepository {
  const _PublicationRepository(this.publications);

  final List<Publication> publications;

  @override
  Future<void> delete(PublicationId id) async {}

  @override
  Future<Publication?> findByAssetLocation(Uri location) async => null;

  @override
  Future<Publication?> findById(PublicationId id) async =>
      publications.where((publication) => publication.id == id).firstOrNull;

  @override
  Future<List<Publication>> listPublications() async => publications;

  @override
  Future<void> save(Publication publication) async {}

  @override
  Stream<List<Publication>> watchPublications() async* {
    yield publications;
  }
}

class _BookCollectionRepository implements BookCollectionRepository {
  const _BookCollectionRepository(
    this.memberships, {
    this.collections = const [],
  });

  final List<BookCollection> collections;

  final Map<String, List<PublicationId>> memberships;

  @override
  Future<void> addPublication(
    String collectionId,
    PublicationId publicationId,
  ) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<BookCollection?> findById(String id) async => null;

  @override
  Future<List<BookCollection>> listCollections() async => collections;

  @override
  Future<List<PublicationId>> listPublicationIds(String collectionId) async =>
      memberships[collectionId] ?? const [];

  @override
  Future<void> removePublication(
    String collectionId,
    PublicationId publicationId,
  ) async {}

  @override
  Future<void> save(BookCollection collection) async {}

  @override
  Stream<List<BookCollection>> watchCollections() async* {
    yield collections;
  }

  @override
  Stream<List<PublicationId>> watchPublicationIds(String collectionId) async* {
    yield memberships[collectionId] ?? const [];
  }
}
