import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/reader_bookmarks_panel.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('bookmarks support add, rename, jump and delete at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _Repository();
      ReadingLocator? selected;
      await tester.pumpWidget(
        _app(repository, (position) => selected = position),
      );
      await tester.tap(find.byTooltip('Bookmarks'));
      await tester.pumpAndSettle();
      expect(find.text('No bookmarks yet'), findsOneWidget);
      await tester.tap(find.byTooltip('Add bookmark'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('bookmark-name')), 'First');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('First'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename bookmark'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('bookmark-name')), 'Renamed');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Renamed'));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderBookmarksPanel), findsNothing);
      expect((selected as TextOffsetLocator).textRange!.start, 12);
      await tester.tap(find.byTooltip('Bookmarks'));
      await tester.pumpAndSettle();
      expect(find.text('Renamed'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('No bookmarks yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('save failure retains the name and locator for retry', (
    tester,
  ) async {
    final repository = _Repository()..failWrite = true;
    await tester.pumpWidget(_app(repository, (_) {}));
    await tester.tap(find.byTooltip('Bookmarks'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add bookmark'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('bookmark-name')), ' ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a bookmark name'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('bookmark-name')), 'Keep me');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not update bookmarks. Please retry.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('bookmark-name')), findsOneWidget);
    repository.failWrite = false;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repository.items.single.name, 'Keep me');
    expect(
      (repository.items.single.locator as TextOffsetLocator).textRange!.start,
      12,
    );
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('load and delete failures retain data and expose retry', (
    tester,
  ) async {
    final repository = _Repository()..failLoad = true;
    repository.items.add(
      ReadingBookmark(
        id: 'existing',
        publicationId: 'book',
        name: 'Existing',
        locator: const PdfPageLocator(3),
        createdAt: DateTime(2026),
      ),
    );
    await tester.pumpWidget(_app(repository, (_) {}));
    await tester.tap(find.byTooltip('Bookmarks'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not load bookmarks. Tap to retry.'),
      findsOneWidget,
    );
    repository.failLoad = false;
    await tester.tap(find.text('Could not load bookmarks. Tap to retry.'));
    await tester.pumpAndSettle();
    repository.failWrite = true;
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Existing'), findsOneWidget);
    expect(repository.items, hasLength(1));
    expect(
      find.text('Could not update bookmarks. Please retry.'),
      findsOneWidget,
    );
  });
}

Widget _app(_Repository repository, ValueChanged<ReadingLocator> onSelected) =>
    ProviderScope(
      overrides: [
        readingBookmarkRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: ReaderBookmarksButton(
              publicationId: 'book',
              currentLocator: () => TextOffsetLocator(
                chapterIndex: 1,
                offset: 0,
                textRange: TextRange(
                  chapterKey: 'chapter',
                  revision: 'r1',
                  start: 12,
                  end: 12,
                ),
              ),
              defaultName: () => 'Position',
              onSelected: onSelected,
            ),
          ),
        ),
      ),
    );

class _Repository implements ReadingBookmarkRepository {
  final items = <ReadingBookmark>[];
  bool failLoad = false;
  bool failWrite = false;
  @override
  Future<List<ReadingBookmark>> list(String publicationId) async {
    if (failLoad) throw StateError('read');
    return List.of(items);
  }

  @override
  Future<void> add(ReadingBookmark bookmark) async {
    if (failWrite) throw StateError('write');
    items.add(bookmark);
  }

  @override
  Future<void> rename(String publicationId, String id, String name) async {
    if (failWrite) throw StateError('write');
    final index = items.indexWhere((item) => item.id == id);
    final old = items[index];
    items[index] = ReadingBookmark(
      id: id,
      publicationId: publicationId,
      name: name,
      locator: old.locator,
      createdAt: old.createdAt,
    );
  }

  @override
  Future<void> delete(String publicationId, String id) async {
    if (failWrite) throw StateError('write');
    items.removeWhere(
      (item) => item.id == id && item.publicationId == publicationId,
    );
  }
}
