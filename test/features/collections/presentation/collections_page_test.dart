import 'package:fbooks/features/library/presentation/publication_browser_controls.dart';
import 'package:fbooks/features/library/presentation/publication_list.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/collection/book_collection_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/features/collections/presentation/collections_page.dart';
import 'package:flutter/gestures.dart';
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
          readingProgressProvider.overrideWith((ref, id) async => null),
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
          readingProgressProvider.overrideWith((ref, id) async => null),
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
    final bookCard = find.byKey(const Key('publication-card-alpha'));
    expect(tester.getRect(desktopHero).left, 24);
    expect(tester.getRect(desktopHero).right, 1256);
    expect(tester.getRect(bookCard).left, 24);
    expect(tester.getRect(bookCard).width, greaterThanOrEqualTo(150));
    await tester.tap(find.byTooltip('Filter and sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descending'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('collection-cover-book-weekend-reads-bobby')),
      findsNWidgets(2),
    );
    await tester.tap(find.byTooltip('Filter and sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ascending'));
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
    'shares collection filters and views while preserving memberships and selection',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final collection = BookCollection(
        id: 'shared',
        name: 'Shared collection',
        kind: BookCollectionKind.custom,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      const local = LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      );
      const remote = LibrarySource(
        id: 'remote',
        kind: LibrarySourceKind.opds,
        name: 'Catalog',
      );
      final books = [
        Publication(
          id: 'alpha',
          source: local,
          title: 'Alpha',
          authors: ['Zoe'],
          format: PublicationFormat.text,
          addedAt: DateTime(2026, 2),
          lastReadAt: DateTime(2026, 1),
        ),
        Publication(
          id: 'beta',
          source: remote,
          title: 'Beta',
          authors: ['Amy'],
          format: PublicationFormat.epub,
          addedAt: DateTime(2026, 1),
          lastReadAt: DateTime(2026, 2),
        ),
        const Publication(
          id: 'outside',
          source: local,
          title: 'Outside',
          format: PublicationFormat.pdf,
        ),
      ];
      final removals = <(String, PublicationId)>[];
      final repository = _BookCollectionRepository({
        'shared': ['beta', 'alpha'],
      }, removals: removals);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            publicationRepositoryProvider.overrideWithValue(
              _PublicationRepository(books),
            ),
            bookCollectionRepositoryProvider.overrideWithValue(repository),
            readingProgressProvider.overrideWith((ref, id) async => null),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BookCollectionDetailPage(collection: collection),
          ),
        ),
      );
      await tester.pumpAndSettle();
      List<PublicationId> visibleIds() => tester
          .widget<PublicationSliver>(find.byType(PublicationSliver))
          .publications
          .map((book) => book.id)
          .toList();
      Future<void> chooseOption<T>(String? submenu, T value) async {
        await tester.tap(find.byTooltip('Filter and sort'));
        await tester.pumpAndSettle();
        if (submenu != null) {
          await tester.tap(find.widgetWithText(SubmenuButton, submenu));
          await tester.pumpAndSettle();
        }
        await tester.tap(
          find.byWidgetPredicate(
            (widget) => widget is RadioMenuButton<T> && widget.value == value,
          ),
        );
        await tester.pumpAndSettle();
      }

      expect(find.byType(PublicationBrowserControls), findsOneWidget);
      expect(visibleIds(), ['alpha', 'beta']);
      await chooseOption('Sort by', PublicationSort.author);
      expect(visibleIds(), ['beta', 'alpha']);
      await chooseOption(null, true);
      expect(visibleIds(), ['alpha', 'beta']);
      await chooseOption('Sort by', PublicationSort.lastRead);
      expect(visibleIds(), ['beta', 'alpha']);
      await chooseOption('Sort by', PublicationSort.added);
      expect(visibleIds(), ['alpha', 'beta']);
      await chooseOption('Source', PublicationSourceFilter.opds);
      expect(visibleIds(), ['beta']);
      await chooseOption('Format', PublicationFormatFilter.text);
      expect(find.byType(PublicationSliver), findsNothing);
      expect(find.text('No matching books'), findsOneWidget);
      // 筛选后编辑书单仍使用全部成员，保存不能误删被筛掉的书。
      await tester.tap(find.byTooltip('Add books'));
      await tester.pumpAndSettle();
      for (final title in ['Alpha', 'Beta']) {
        expect(
          tester
              .widget<CheckboxListTile>(
                find.widgetWithText(CheckboxListTile, title),
              )
              .value,
          isTrue,
        );
      }
      expect(
        tester
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, 'Outside'),
            )
            .value,
        isFalse,
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(removals, isEmpty);
      await chooseOption('Format', PublicationFormatFilter.all);
      await chooseOption('Source', PublicationSourceFilter.all);
      expect(visibleIds(), ['alpha', 'beta']);
      await tester.longPress(find.byKey(const Key('publication-card-alpha')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<PublicationSliver>(find.byType(PublicationSliver))
            .selectedPublicationIds,
        {'alpha'},
      );
      expect(find.byKey(const Key('publication-card-alpha')), findsOneWidget);
      await tester.tap(find.byTooltip('Show list'));
      await tester.pumpAndSettle();
      final alphaRow = find.widgetWithText(ListTile, 'Alpha');
      expect(
        tester
            .widget<Checkbox>(
              find.descendant(of: alphaRow, matching: find.byType(Checkbox)),
            )
            .value,
        isTrue,
      );
      await tester.tap(find.byTooltip('Show cards'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<PublicationSliver>(find.byType(PublicationSliver))
            .selectedPublicationIds,
        {'alpha'},
      );
      await tester.tap(find.byTooltip('Done selecting'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('publication-card-alpha')),
          matching: find.byTooltip('Book actions'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      await tester.tap(find.text('Remove from this collection'));
      await tester.pumpAndSettle();
      expect(removals, [('shared', 'alpha')]);
      await tester.tap(find.byTooltip('Show list'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Beta'),
          matching: find.byTooltip('Remove from this collection'),
        ),
      );
      await tester.pumpAndSettle();
      expect(removals.last, ('shared', 'beta'));
      await tester.tapAt(
        tester.getCenter(find.widgetWithText(ListTile, 'Alpha')),
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.text('Open / continue reading'), findsOneWidget);
      expect(find.text('Remove from this collection'), findsOneWidget);
      await tester.tap(find.text('Remove from this collection'));
      await tester.pumpAndSettle();
      expect(removals.last, ('shared', 'alpha'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'system collections hide epoch dates and keep all controls usable',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readingProgressProvider.overrideWith((ref, id) async => null),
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
      await tester.tap(find.byTooltip('Filter and sort'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sort by'));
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
    this.removals,
  });

  final List<BookCollection> collections;
  final List<(String, PublicationId)>? removals;

  final Map<String, List<PublicationId>> memberships;

  @override
  Future<void> setPublications(
    String collectionId,
    Set<PublicationId> publicationIds, {
    required bool included,
  }) async {
    for (final id in publicationIds) {
      if (included) {
        await addPublication(collectionId, id);
      } else {
        await removePublication(collectionId, id);
      }
    }
  }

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
  ) async {
    removals?.add((collectionId, publicationId));
  }

  @override
  Future<void> createWithPublications(
    BookCollection collection,
    Set<PublicationId> publicationIds,
  ) async {
    await save(collection);
    await setPublications(collection.id, publicationIds, included: true);
  }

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
