import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/local_database.dart';

import '../../../support/memory_reading_annotations.dart';
import '../../../support/memory_reading_statistics.dart';

import 'dart:async';
import 'dart:io';

import 'package:pdfrx/pdfrx.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/data/reader/pdf_reading_source.dart';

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
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/reader_settings_expectations.dart';

void main() {
  for (final (width, settleMenu) in [
    (800.0, false),
    (800.0, true),
    (400.0, false),
    (400.0, true),
  ]) {
    testWidgets(
      'short PDF highlight tap saves width=$width settle=$settleMenu',
      (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final directory = await tester.runAsync(
          () => Directory.systemTemp.createTemp('fbooks-pdf-short-tap-'),
        );
        final file = File('${directory!.path}/book.pdf');
        await tester.runAsync(() => file.writeAsBytes([1]));
        final previousEngine = PdfrxEntryFunctions.instance;
        final previousCache = Pdfrx.cacheDirectoryPath;
        PdfrxEntryFunctions.instance = _SelectionPdfEngine();
        Pdfrx.cacheDirectoryPath = directory.path;
        addTearDown(() async {
          PdfrxEntryFunctions.instance = previousEngine;
          Pdfrx.cacheDirectoryPath = previousCache;
          await directory.delete(recursive: true);
        });
        final annotations = MemoryReadingAnnotations();
        await tester.pumpWidget(
          _app(
            _PublicationRepository(
              _publication(
                assets: [
                  PublicationAsset(
                    id: 'asset',
                    publicationId: 'pdf',
                    kind: PublicationAssetKind.localFile,
                    location: file.uri,
                  ),
                ],
              ),
            ),
            annotations: annotations,
          ),
        );
        await tester.pumpAndSettle();
        final controller = tester
            .widget<PdfViewer>(find.byType(PdfViewer))
            .controller!;
        final loadedText = await controller.document.pages.single
            .loadStructuredText();
        expect(loadedText.fullText, contains('saved'));
        final page = controller.layout.pageLayouts.single;
        final point = controller.documentToGlobal(
          page.topLeft + const Offset(83, 62),
        )!;
        final selection = await tester.startGesture(
          point,
          kind: PointerDeviceKind.touch,
        );
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 1));
        await selection.up();
        final highlight = find.text('Highlight');
        await tester.pump();
        if (highlight.evaluate().isEmpty) {
          await tester.tap(find.byTooltip('More'));
          await tester.pump();
        }
        for (
          var frame = 0;
          frame < 12 && highlight.hitTestable().evaluate().isEmpty;
          frame++
        ) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(highlight.hitTestable(), findsOneWidget);
        if (settleMenu) await tester.pumpAndSettle();
        final beforeButton = highlight.evaluate().single;
        final save = await tester.startGesture(
          tester.getCenter(highlight),
          kind: PointerDeviceKind.touch,
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(identical(beforeButton, highlight.evaluate().single), isTrue);
        await save.up(timeStamp: const Duration(milliseconds: 50));
        await tester.pumpAndSettle();
        expect(annotations.items, hasLength(1));
        expect(annotations.items.single.quote, 'saved');
        final locator = annotations.items.single.locator as PdfPageLocator;
        expect(locator.textRanges.single.start, 2);
        expect(locator.textRanges.single.end, 7);
        expect(controller.pageNumber, 1);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('PDF page input survives keyboard resize during navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final directory = await tester.runAsync(
      () => Directory.systemTemp.createTemp('fbooks-pdf-navigation-'),
    );
    final file = File('${directory!.path}/book.pdf');
    await tester.runAsync(() => file.writeAsBytes([1]));
    final previousEngine = PdfrxEntryFunctions.instance;
    final previousCache = Pdfrx.cacheDirectoryPath;
    PdfrxEntryFunctions.instance = _NavigationPdfEngine();
    Pdfrx.cacheDirectoryPath = directory.path;
    addTearDown(() async {
      PdfrxEntryFunctions.instance = previousEngine;
      Pdfrx.cacheDirectoryPath = previousCache;
      await directory.delete(recursive: true);
    });
    final progress = _ProgressRepository();
    await tester.pumpWidget(
      _app(
        _PublicationRepository(
          _publication(
            assets: [
              PublicationAsset(
                id: 'asset',
                publicationId: 'pdf',
                kind: PublicationAssetKind.localFile,
                location: file.uri,
              ),
            ],
          ),
        ),
        progressRepository: progress,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 400));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    final input = find.byKey(const Key('reader-page-input'));
    expect(input.hitTestable(), findsOneWidget);
    await tester.showKeyboard(input);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tester.enterText(input, '9');
    expect(tester.widget<TextField>(input).controller!.text, '9');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 32));
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    final viewer = tester.widget<PdfViewer>(find.byType(PdfViewer));
    expect(viewer.controller!.pageNumber, 9);
    expect(tester.widget<TextField>(input).controller!.text, '9');
    // 旧动画结束时不能清掉后发请求的目标。
    await tester.showKeyboard(input);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tester.enterText(input, '3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 32));
    await tester.enterText(input, '5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 32));
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    expect(viewer.controller!.pageNumber, 5);
    expect(tester.widget<TextField>(input).controller!.text, '5');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect((progress.saved.last.locator as PdfPageLocator).pageNumber, 5);
    expect(tester.takeException(), isNull);
  });

  test('explicit PDF navigation can select the last fully visible page in a wide window', () {
    const viewport = Rect.fromLTRB(905.8, 0, 1960, 736);
    const pages = [
      Rect.fromLTRB(8, 8, 488, 728),
      Rect.fromLTRB(496, 8, 976, 728),
      Rect.fromLTRB(984, 8, 1464, 728),
      Rect.fromLTRB(1472, 8, 1952, 728),
    ];
    expect(mostVisiblePdfPage(viewport, pages, currentPage: 3), 3);
    expect(mostVisiblePdfPage(viewport, pages, currentPage: 4), 4);
  });

  testWidgets(
    'PDF background and exit save before debounce and retry failed writes',
    (tester) async {
      final directory = await tester.runAsync(
        () => Directory.systemTemp.createTemp('fbooks-pdf-lifecycle-'),
      );
      final file = File('${directory!.path}/book.pdf');
      await tester.runAsync(() => file.writeAsBytes([1]));
      final previousEngine = PdfrxEntryFunctions.instance;
      final previousCache = Pdfrx.cacheDirectoryPath;
      PdfrxEntryFunctions.instance = _PendingPdfEngine();
      Pdfrx.cacheDirectoryPath = directory.path;
      addTearDown(() async {
        PdfrxEntryFunctions.instance = previousEngine;
        Pdfrx.cacheDirectoryPath = previousCache;
        await directory.delete(recursive: true);
      });
      final repository = _ProgressRepository()..failWrites = true;
      await tester.pumpWidget(
        _app(
          _PublicationRepository(
            _publication(
              assets: [
                PublicationAsset(
                  id: 'asset',
                  publicationId: 'pdf',
                  kind: PublicationAssetKind.localFile,
                  location: file.uri,
                ),
              ],
            ),
          ),
          progressRepository: repository,
        ),
      );
      await tester.pump();
      await tester.pump();
      final viewer = tester.widget<PdfViewer>(find.byType(PdfViewer));
      viewer.params.onPageChanged!(2);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(repository.saved, isEmpty);
      repository.failWrites = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect((repository.saved.single.locator as PdfPageLocator).pageNumber, 2);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      viewer.params.onPageChanged!(3);
      await tester.binding.handleRequestAppExit();
      expect((repository.saved.last.locator as PdfPageLocator).pageNumber, 3);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(repository.saved, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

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
        width < 600 ? findsOneWidget : findsNothing,
      );
      expect(
        find.byKey(const Key('pdf-reader-desktop-settings')),
        width >= 600 ? findsOneWidget : findsNothing,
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
  _ProgressRepository? progressRepository,
  MemoryReadingAnnotations? annotations,
}) => ProviderScope(
  overrides: [
    localDatabaseProvider.overrideWith((ref) {
      final database = LocalDatabase.forTesting(NativeDatabase.memory());
      ref.onDispose(() => unawaited(database.close()));
      return database;
    }),
    pdfReadingSourceFactoryProvider.overrideWithValue(
      (file) async => _InputSource(file.path),
    ),
    readingAnnotationRepositoryProvider.overrideWithValue(
      annotations ?? MemoryReadingAnnotations(),
    ),
    readingStatisticsRepositoryProvider.overrideWith((ref) {
      final repository = MemoryReadingStatistics();
      ref.onDispose(repository.close);
      return repository;
    }),
    readingStatisticsPreferencesRepositoryProvider.overrideWithValue(
      MemoryReadingStatisticsPreferences(),
    ),
    publicationRepositoryProvider.overrideWithValue(repository),
    pdfReadingPreferencesRepositoryProvider.overrideWithValue(
      preferences ?? _PdfPreferencesRepository(),
    ),
    readingProgressRepositoryProvider.overrideWithValue(
      progressRepository ?? _ProgressRepository(),
    ),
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

class _InputSource extends Fake implements PdfReadingSource {
  _InputSource(this.path);
  final String path;
  @override
  AnnotationSourceIdentity get identity => AnnotationSourceIdentity(
    scope: 'original-file',
    sha256: List.filled(64, 'a').join(),
  );
  @override
  late final PdfDocumentRef documentRef = PdfDocumentRefFile(path);
  @override
  Future<void> releaseIfUnused() async {}
}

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

class _ProgressRepository extends Fake implements ReadingProgressRepository {
  bool failWrites = false;
  final saved = <ReadingProgress>[];
  @override
  Future<void> save(ReadingProgress progress) async {
    if (failWrites) throw StateError('Storage unavailable');
    saved.add(progress);
  }
}

class _PendingPdfEngine extends Fake implements PdfrxEntryFunctions {
  @override
  Future<void> init() async {}
  @override
  Future<PdfDocument> openFile(
    String filePath, {
    PdfPasswordProvider? passwordProvider,
    bool firstAttemptByEmptyPassword = true,
    bool useProgressiveLoading = false,
  }) => Completer<PdfDocument>().future;
}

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

class _NavigationPdfEngine extends _PendingPdfEngine {
  @override
  Future<PdfDocument> openFile(
    String filePath, {
    PdfPasswordProvider? passwordProvider,
    bool firstAttemptByEmptyPassword = true,
    bool useProgressiveLoading = false,
  }) async => _NavigationDocument();
}

class _NavigationDocument extends PdfDocument {
  _NavigationDocument() : super(sourceName: 'memory:navigation');
  @override
  late final List<PdfPage> pages = [
    for (var i = 1; i <= 9; i++) _NavigationPage(this, i),
  ];
  @override
  PdfPermissions? get permissions => null;
  @override
  bool get isEncrypted => false;
  @override
  Stream<PdfDocumentEvent> get events => const Stream.empty();
  @override
  Future<void> dispose() async {}
  @override
  Future<void> loadPagesProgressively<T>({
    PdfPageLoadingCallback<T>? onPageLoadProgress,
    T? data,
    Duration loadUnitDuration = const Duration(milliseconds: 250),
  }) async {}
  @override
  Future<List<PdfOutlineNode>> loadOutline() async => [];
  @override
  bool isIdenticalDocumentHandle(Object? other) => identical(this, other);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NavigationPage extends Fake implements PdfPage {
  _NavigationPage(this.document, this.pageNumber);
  @override
  final PdfDocument document;
  @override
  final int pageNumber;
  @override
  double get width => 612;
  @override
  double get height => 792;
  @override
  PdfPageRotation get rotation => PdfPageRotation.none;
  @override
  bool get isLoaded => true;
  @override
  Future<PdfPageRawText?> loadText() async => null;
  @override
  Future<List<PdfLink>> loadLinks({
    bool compact = false,
    bool enableAutoLinkDetection = true,
  }) async => [];
  @override
  PdfPageRenderCancellationToken createCancellationToken() =>
      _NavigationToken();
  @override
  Future<PdfImage?> render({
    int x = 0,
    int y = 0,
    int? width,
    int? height,
    double? fullWidth,
    double? fullHeight,
    int? backgroundColor,
    PdfPageRotation? rotationOverride,
    PdfAnnotationRenderingMode annotationRenderingMode =
        PdfAnnotationRenderingMode.annotationAndForms,
    int flags = PdfPageRenderFlags.none,
    PdfPageRenderCancellationToken? cancellationToken,
  }) async => null;
}

class _NavigationToken implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

class _SelectionPdfEngine extends _PendingPdfEngine {
  @override
  Future<PdfDocument> openFile(
    String filePath, {
    PdfPasswordProvider? passwordProvider,
    bool firstAttemptByEmptyPassword = true,
    bool useProgressiveLoading = false,
  }) async => _SelectionDocument();
}

class _SelectionDocument extends _NavigationDocument {
  late final List<PdfPage> _selectionPages = [_SelectionPage(this, 1)];

  @override
  List<PdfPage> get pages => _selectionPages;
}

class _SelectionPage extends _NavigationPage {
  _SelectionPage(super.document, super.pageNumber);
  @override
  Future<PdfPageRawText?> loadText() async {
    const text = 'A saved highlight survives a quick tap.';
    return PdfPageRawText(text, [
      for (var i = 0; i < text.length; i++)
        PdfRect(50 + i * 9.0, 740, 58 + i * 9.0, 720),
    ]);
  }
}
