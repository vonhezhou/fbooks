import 'dart:async';

import 'package:fbooks/domain/reading/reading_mode.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fbooks/features/reader/presentation/pdf_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/reader_settings_expectations.dart';

void main() {
  test(
    'finds the visible PDF page in horizontal layouts with mixed page sizes',
    () {
      final page = mostVisiblePdfPage(
        const Rect.fromLTWH(1400, 0, 7200, 5075),
        const [
          Rect.fromLTWH(8, 5000, 612, 792),
          Rect.fromLTWH(628, 5000, 792, 612),
          Rect.fromLTWH(1428, 8, 7200, 10800),
        ],
        currentPage: 1,
      );
      expect(page, 3);
    },
  );

  test(
    'keeps the current page when PDF visibility is equal or outside the pages',
    () {
      const pages = [
        Rect.fromLTWH(0, 0, 100, 100),
        Rect.fromLTWH(100, 0, 100, 100),
      ];
      expect(
        mostVisiblePdfPage(
          const Rect.fromLTWH(0, 0, 200, 100),
          pages,
          currentPage: 2,
        ),
        2,
      );
      expect(
        mostVisiblePdfPage(
          const Rect.fromLTWH(500, 500, 100, 100),
          pages,
          currentPage: 2,
        ),
        2,
      );
    },
  );

  for (final direction in PdfScrollDirection.values) {
    test(
      'PDF paired pages retain mixed sizes and an odd final page in $direction',
      () {
        const sizes = [Size(100, 200), Size(150, 100), Size(80, 120)];
        final preferences = PdfReadingPreferences(
          direction: direction,
          doublePage: true,
          pageGap: 10,
        );
        final layout = layoutPdfPages(sizes, preferences: preferences);
        expect(layout.pageLayouts.map((rect) => rect.size), sizes);
        final first = layout.pageLayouts[0];
        final second = layout.pageLayouts[1];
        final last = layout.pageLayouts[2];
        expect(second.left - first.right, 10);
        expect(first.center.dy, second.center.dy);
        expect(first.overlaps(second), isFalse);
        final spread = first.expandToInclude(second);
        if (direction == PdfScrollDirection.horizontal) {
          expect(last.left - spread.right, 10);
          expect(last.center.dy, spread.center.dy);
        } else {
          expect(last.top - spread.bottom, 10);
          expect(last.center.dx, spread.center.dx);
        }
        for (final rect in layout.pageLayouts) {
          expect(
            (Offset.zero & layout.documentSize).contains(rect.topLeft),
            isTrue,
          );
          expect(
            (Offset.zero & layout.documentSize).contains(rect.bottomRight),
            isTrue,
          );
        }
        final single = layoutPdfPages(
          sizes,
          preferences: preferences.copyWith(doublePage: false),
        );
        expect(single.pageLayouts.map((rect) => rect.size), sizes);
        if (direction == PdfScrollDirection.vertical) {
          expect(single.pageLayouts[1].top, greaterThan(first.bottom));
        }
      },
    );
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final width in [390.0, 800.0, 1200.0]) {
    testWidgets('PDF settings adapt to $width and persist preferences', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final preferences = _PdfPreferencesRepository();
      await tester.pumpWidget(
        _app(_PublicationRepository(_publication()), preferences: preferences),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Reading settings'));
      await tester.pumpAndSettle();
      expect(
        find.byType(BottomSheet),
        width < 1200 ? findsOneWidget : findsNothing,
      );
      expect(
        find.byKey(const Key('pdf-reader-desktop-settings')),
        width >= 1200 ? findsOneWidget : findsNothing,
      );
      expectCommonReaderSettings(tester);
      expect(find.text('Shader'), findsNothing);
      await tester.tap(find.text('Page curl').last);
      await tester.pumpAndSettle();
      await selectShaderRenderer(tester);
      await tester.tap(find.byType(DropdownButtonFormField<PdfPageFit>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fit width').last);
      await tester.pumpAndSettle();
      expect(preferences.preferences.fit, PdfPageFit.width);
      await tester.tap(find.text('Horizontal scroll').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Double page'));
      await tester.pumpAndSettle();
      expect(preferences.preferences.readingMode, ReadingMode.horizontalScroll);
      expect(preferences.preferences.doublePage, isTrue);
      await tester.tap(
        find.byType(DropdownButtonFormField<PdfReaderBackground>),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light').last);
      await tester.pumpAndSettle();
      expect(preferences.preferences.background, PdfReaderBackground.light);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        Colors.white,
      );

      await tester.tap(find.byTooltip('Close settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Reading settings'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DropdownButtonFormField<PdfPageFit>>(
              find.byType(DropdownButtonFormField<PdfPageFit>),
            )
            .initialValue,
        PdfPageFit.width,
      );
      expect(
        tester
            .widget<SegmentedButton<bool>>(
              find.byKey(const Key('pdf-reading-page-layout')),
            )
            .selected,
        {true},
      );
      expect(
        tester
            .widget<SegmentedButton<ReadingMode>>(
              find.byType(SegmentedButton<ReadingMode>),
            )
            .selected,
        {ReadingMode.horizontalScroll},
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'failed PDF preference writes allow a subsequent successful change',
    (tester) async {
      final preferences = _PdfPreferencesRepository()..fail = true;
      await tester.pumpWidget(
        _app(_PublicationRepository(_publication()), preferences: preferences),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Reading settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<PdfPageFit>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fit width').last);
      await tester.pumpAndSettle();
      expect(preferences.preferences.fit, PdfPageFit.page);
      preferences.fail = false;
      await tester.tap(find.byType(DropdownButtonFormField<PdfPageFit>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fit width').last);
      await tester.pumpAndSettle();
      expect(preferences.preferences.fit, PdfPageFit.width);
      preferences.fail = true;
      await tester.tap(find.text('Double page'));
      await tester.pumpAndSettle();
      expect(preferences.preferences.doublePage, isFalse);
      expect(
        tester
            .widget<SegmentedButton<bool>>(
              find.byKey(const Key('pdf-reading-page-layout')),
            )
            .selected,
        {false},
      );
      preferences.fail = false;
      await tester.tap(find.text('Double page'));
      await tester.pumpAndSettle();
      expect(preferences.preferences.doublePage, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'waits for PDF progress and keeps unavailable-file controls usable',
    (tester) async {
      final progress = Completer<ReadingProgress?>();
      final repository = _PublicationRepository(_publication());
      await tester.pumpWidget(_app(repository, progress: progress.future));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('A local PDF file is required.'), findsNothing);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.byKey(const Key('reader-page-input')), findsNothing);

      progress.complete(null);
      await tester.pumpAndSettle();
      expect(find.text('A local PDF file is required.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(repository.findCalls, 1);
    },
  );

  testWidgets(
    'PDF theme rebuild preserves metadata lookup and the missing-file state',
    (tester) async {
      final repository = _PublicationRepository(
        _publication(
          assets: [
            PublicationAsset(
              id: 'pdf-file',
              publicationId: 'pdf',
              kind: PublicationAssetKind.localFile,
              location: Uri.file('/missing-fbooks-reader-test.pdf'),
            ),
          ],
        ),
      );
      await tester.pumpWidget(_app(repository));
      await tester.pumpAndSettle();
      expect(find.text('The imported PDF file is missing.'), findsOneWidget);
      await tester.pumpWidget(_app(repository, dark: true));
      await tester.pumpAndSettle();
      expect(find.text('The imported PDF file is missing.'), findsOneWidget);
      expect(repository.findCalls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shows PDF loading failures with a close action', (tester) async {
    await tester.pumpWidget(_app(_PublicationRepository(null, fail: true)));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Unable to open this publication.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Close'), findsOneWidget);
    expect(find.byKey(const Key('reader-page-input')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Publication _publication({List<PublicationAsset> assets = const []}) =>
    Publication(
      id: 'pdf',
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
      title: 'PDF book',
      format: PublicationFormat.pdf,
      assets: assets,
    );

Widget _app(
  _PublicationRepository repository, {
  Future<ReadingProgress?>? progress,
  bool dark = false,
  _PdfPreferencesRepository? preferences,
}) => ProviderScope(
  overrides: [
    publicationRepositoryProvider.overrideWithValue(repository),
    pdfReadingPreferencesRepositoryProvider.overrideWithValue(
      preferences ?? _PdfPreferencesRepository(),
    ),
    readingProgressRepositoryProvider.overrideWithValue(_ProgressRepository()),
    readingProgressProvider('pdf')
        .overrideWith((ref) => progress ?? Future.value(null)),
  ],
  child: MaterialApp(
    theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const PdfReaderPage(publicationId: 'pdf', title: 'PDF book'),
  ),
);

class _PublicationRepository extends Fake implements PublicationRepository {
  _PublicationRepository(this.publication, {this.fail = false});
  final Publication? publication;
  final bool fail;
  var findCalls = 0;

  @override
  Future<Publication?> findById(PublicationId id) async {
    findCalls++;
    if (fail) throw StateError('Metadata unavailable');
    return publication;
  }
}

class _ProgressRepository extends Fake implements ReadingProgressRepository {}

class _PdfPreferencesRepository implements PdfReadingPreferencesRepository {
  var preferences = const PdfReadingPreferences();
  var fail = false;

  @override
  Future<PdfReadingPreferences> load() async => preferences;

  @override
  Future<void> save(PdfReadingPreferences value) async {
    if (fail) throw StateError('Storage unavailable');
    preferences = value;
  }
}
