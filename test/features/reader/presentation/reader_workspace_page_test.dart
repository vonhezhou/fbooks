import 'package:drift/native.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/application/webdav/progress_profile.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/epub_progress_store.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/webdav/webdav_progress.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../support/mansou_fakes.dart';

import 'package:fbooks/domain/reading/reader_hardware_keys.dart';
import 'package:fbooks/domain/reading/reader_assistance_preferences.dart';
import 'package:fbooks/data/preferences/shared_preferences_reader_assistance_repository.dart';

import '../../../support/memory_reader_hardware_keys.dart';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/features/speech/presentation/speech_player.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/library/presentation/publication_list.dart';
import 'package:fbooks/features/library/presentation/publication_browser_controls.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/statistics/reading_timer.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/features/reader/presentation/reader_font_settings.dart';
import 'package:fbooks/features/reader/presentation/reader_statistics.dart';
import 'package:fbooks/features/reader/presentation/reader_workspace_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/memory_reading_annotations.dart';
import '../../../support/memory_reading_statistics.dart';

const source = LibrarySource(
  id: 'local',
  kind: LibrarySourceKind.local,
  name: 'Local',
);
const first = Publication(
  id: 'first',
  source: source,
  title: 'First book',
  format: PublicationFormat.text,
);
const second = Publication(
  id: 'second',
  source: source,
  title: 'Second book',
  format: PublicationFormat.epub,
);

class Session implements FlowReadingSession {
  Session(String id)
    : document = FlowDocument(
        publicationId: id,
        chapters: [
          FlowChapter(
            index: 0,
            title: 'Body',
            sourceKey: '$id:body',
            text: List.generate(
              120,
              (i) =>
                  'Paragraph $i. This text exercises independent pages and stable reading positions. 中文阅读。',
            ).join('\n'),
          ),
        ],
      );
  @override
  final FlowDocument document;
  @override
  Future<FlowChapter> loadChapter(int index) async => document.chapters[index];
  @override
  Future<void> close() async {}
}

class _SyncFile extends Session
    implements FlowAnnotationEvidenceReadingSession, FlowReadingSessionFactory {
  _SyncFile() : super(first.id);

  @override
  final AnnotationSourceIdentity annotationSourceIdentity =
      AnnotationSourceIdentity(scope: 'original-file', sha256: 'b' * 64);

  @override
  Future<FlowReadingSession> open(Publication publication) async => this;
}

class Progress implements ReadingProgressRepository {
  final values = <String, ReadingProgress>{};
  bool fail = false;
  @override
  Future<ReadingProgress?> load(String publicationId) async =>
      values[publicationId];
  @override
  Future<void> save(ReadingProgress progress) async {
    if (fail) throw StateError('write failed');
    values[progress.publicationId] = progress;
  }
}

void main() {
  late TestReadingStatisticsClock clock;
  late MemoryReadingStatistics statistics;
  late Progress progress;
  late Map<String, int> opens;
  var libraryError = false;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    clock = TestReadingStatisticsClock();
    statistics = MemoryReadingStatistics();
    progress = Progress();
    opens = {};
    libraryError = false;
  });
  tearDown(() => statistics.close());

  Finder pane(String id) => find.byKey(ValueKey(id), skipOffstage: false);
  ReaderStatisticsState timer(WidgetTester tester, String id) => tester.state(
    find.descendant(
      of: pane(id),
      matching: find.byType(ReaderStatistics, skipOffstage: false),
      skipOffstage: false,
    ),
  );
  ReaderPageNavigation navigation(WidgetTester tester, String id) =>
      tester.widget(
        find.descendant(
          of: pane(id),
          matching: find.byType(ReaderPageNavigation, skipOffstage: false),
          skipOffstage: false,
        ),
      );
  Future<void> advance(WidgetTester tester, int seconds) async {
    clock.advance(Duration(seconds: seconds));
    await tester.pump(Duration(seconds: seconds));
    await tester.pump();
  }

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1280, 820),
    double devicePixelRatio = 1,
    bool playbackHost = false,
    Widget? home,
    LocalDatabase? database,
    ProgressProfile? profile,
    EpubProgressSync? sync,
    ReadingProgressRepository? repository,
    MemoryReaderHardwareKeys? hardware,
    TextReadingPreferences preferences = const TextReadingPreferences(
      mode: TextReadingMode.horizontal,
    ),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          epubCfiAvailableProvider.overrideWith((ref, id) async => false),
          if (database != null)
            localDatabaseProvider.overrideWithValue(database),
          speechPlaybackProvider.overrideWith(
            (ref) => Stream.value(const SpeechPlayback()),
          ),
          audioPlaybackProvider.overrideWith(
            (ref) => Stream.value(const AudioPlayback()),
          ),
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => Stream.value(const MediaOverlayPlayback()),
          ),
          if (hardware != null)
            readerHardwareKeysProvider.overrideWithValue(hardware),
          libraryPublicationsProvider.overrideWith(
            (ref) => libraryError
                ? Stream<List<Publication>>.error(StateError('library'))
                : Stream.value([first, second]),
          ),
          flowReadingSessionProvider.overrideWith((ref, id) async {
            opens.update(id, (value) => value + 1, ifAbsent: () => 1);
            return Session(id);
          }),
          if (profile != null)
            progressProfileProvider.overrideWithValue(profile),
          if (sync != null) epubProgressSyncProvider.overrideWithValue(sync),
          readingProgressRepositoryProvider.overrideWithValue(
            repository ?? progress,
          ),
          readingAnnotationRepositoryProvider.overrideWithValue(
            MemoryReadingAnnotations(),
          ),
          readerFontsProvider.overrideWith((ref) async => []),
          textReadingPreferencesProvider.overrideWith(
            (ref) async => preferences,
          ),
          readingStatisticsRepositoryProvider.overrideWithValue(statistics),
          readingStatisticsPreferencesRepositoryProvider.overrideWithValue(
            MemoryReadingStatisticsPreferences(),
          ),
          readingStatisticsClockProvider.overrideWithValue(clock),
        ],
        child: MaterialApp(
          theme: playbackHost ? buildFbooksTheme(Brightness.light) : null,
          builder: playbackHost
              ? (context, child) => Overlay.wrap(
                  child: SpeechPlaybackHost(onOpen: () {}, child: child!),
                )
              : null,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home ?? const ReaderWorkspacePage(publication: first),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final mode in [
    'disabled',
    'download',
    'skip',
    'offline',
    'failed save',
    'revoked',
  ]) {
    testWidgets('WebDAV $mode at workspace open and close', (tester) async {
      final db = LocalDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftReadingProgressRepository(db);
      final book = first.withAssets([
        PublicationAsset(
          id: 'asset',
          publicationId: first.id,
          kind: PublicationAssetKind.localFile,
          location: Uri.file('/test.txt'),
        ),
      ]);
      await DriftPublicationRepository(db).save(book);
      final file = _SyncFile();
      final index = FlowTextIndex(file.document.chapters.single);
      await repo.save(
        ReadingProgress(
          publicationId: first.id,
          locator: TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            textRange: index.range(1, 1),
          ),
          updatedAt: DateTime.now(),
        ),
      );
      final target = ProgressTarget(
        'https://example.invalid/sync/',
        RemoteFileLogin('reader', 'secret'),
      );
      final vault = MemoryMansouTokens();
      final profile = ProgressProfile(vault);
      await profile.save(target);
      if (mode != 'disabled') {
        await profile.setAutomatic(first.id, target, true);
      }
      final methods = <String>[];
      var body = encodeProgressPoint(
        TextProgressPoint(
          format: SyncFormat.txt,
          digest: file.annotationSourceIdentity.sha256,
          chapter: 0,
          revision: index.revision,
          start: mode == 'failed save' || mode == 'revoked' ? 1 : 400,
        ),
      );
      final remote = WebdavProgress(
        MockClient((r) async {
          methods.add(r.method);
          expect(r.url.path, contains('fbooks-txt-v1-'));
          if (mode == 'offline') throw http.ClientException('offline');
          if (r.method == 'PUT') {
            expect(r.headers['If-Match'], '"first"');
            body = r.body;
            return http.Response('', 204);
          }
          return http.Response(
            body,
            200,
            headers: {'etag': methods.contains('PUT') ? '"second"' : '"first"'},
          );
        }),
      );
      final sync = EpubProgressSync(
        EpubProgressStore(db, (_) => false),
        remote,
        file,
      );
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      progress.fail = true;
      await pump(
        tester,
        database: db,
        profile: profile,
        sync: sync,
        repository: mode == 'failed save' ? progress : repo,
        home: ValueListenableBuilder<bool>(
          valueListenable: visible,
          builder: (_, show, _) => show
              ? ReaderWorkspacePage(publication: book)
              : const Scaffold(body: Text('library')),
        ),
      );
      if (mode == 'download' || mode == 'skip') {
        expect(opens, isEmpty);
        final l = AppLocalizations.of(
          tester.element(find.byType(ReaderWorkspacePage)),
        );
        await tester.tap(
          find.text(
            mode == 'download' ? l.epubSyncDownload : l.autoProgressSkip,
          ),
        );
        await tester.pumpAndSettle();
      }
      expect(opens[first.id], 1);
      if (mode == 'download') {
        expect(
          tester
              .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
              .initialPosition
              .textRange
              ?.start,
          400,
        );
      }
      if (mode == 'revoked') {
        await ProgressProfile(vault).forget();
      }
      navigation(tester, first.id).onPageSelected(4);
      await tester.pump();
      visible.value = false;
      await tester.pumpAndSettle();
      if (mode == 'download') {
        expect(methods, ['GET', 'GET', 'GET', 'PUT', 'GET']);
        final locator =
            (await repo.load(first.id))!.locator as TextOffsetLocator;
        expect(locator.textRange!.start, greaterThan(400));
        expect(
          (decodeProgressPoint(body) as TextProgressPoint).start,
          locator.textRange!.start,
        );
      } else {
        expect(methods, mode == 'disabled' ? isEmpty : ['GET']);
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final landscape in [false, true]) {
    for (final mode in [TextReadingMode.horizontal, TextReadingMode.scroll]) {
      testWidgets(
        'reader respects device insets and touch $mode landscape=$landscape',
        (tester) async {
          final size = landscape ? const Size(844, 390) : const Size(390, 844);
          final insets = landscape
              ? const FakeViewPadding(left: 47, right: 47, bottom: 21)
              : const FakeViewPadding(top: 47, bottom: 34);
          tester.view.padding = insets;
          addTearDown(tester.view.resetPadding);
          await pump(
            tester,
            size: size,
            preferences: TextReadingPreferences(mode: mode),
          );
          final viewport = find.byType(FlowContentViewport).hitTestable();
          final bounds = tester.getRect(viewport);
          expect(bounds.top, greaterThanOrEqualTo(insets.top));
          expect(bounds.left, greaterThanOrEqualTo(insets.left));
          expect(bounds.right, lessThanOrEqualTo(size.width - insets.right));
          expect(bounds.bottom, lessThanOrEqualTo(size.height - insets.bottom));
          await tester.drag(
            viewport,
            mode == TextReadingMode.scroll
                ? Offset(0, -bounds.height * .5)
                : Offset(-bounds.width * .7, 0),
          );
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 500));
          expect(
            (progress.values[first.id]!.locator as TextOffsetLocator)
                .textRange!
                .start,
            greaterThan(0),
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  Future<void> showControls(WidgetTester tester, String id) async {
    if (find
        .descendant(of: pane(id), matching: find.byTooltip('Reading settings'))
        .hitTestable()
        .evaluate()
        .isNotEmpty) {
      return;
    }
    final region = find.descendant(
      of: pane(id),
      matching: find.byKey(const Key('text-reader-stage-gesture')),
    );
    await tester.tapAt(tester.getCenter(region));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
  }

  Future<void> pair(
    WidgetTester tester, {
    String from = 'first',
    String to = 'second',
  }) async {
    await showControls(tester, from);
    final toolbar = tester.widget<ReaderToolbar>(
      find.descendant(of: pane(from), matching: find.byType(ReaderToolbar)),
    );
    // 通过真实工具栏菜单打开选择器。
    final menu = find.descendant(
      of: pane(from),
      matching: find.byTooltip('Reading actions'),
    );
    if (menu.evaluate().isNotEmpty) {
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open another book alongside'));
    } else {
      expect(toolbar.title, from == 'first' ? 'First book' : 'Second book');
      await tester.tap(find.byTooltip('Open another book alongside'));
    }
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('reader-companion-$from')), findsNothing);
    await tester.tap(find.byKey(ValueKey('reader-companion-$to')));
    await tester.pumpAndSettle();
  }

  for (final contact in [Duration.zero, const Duration(milliseconds: 50)]) {
    testWidgets(
      'workspace resize first timer tap ${contact.inMilliseconds}ms',
      (tester) async {
        tester.view.padding = const FakeViewPadding(top: 36, bottom: 42);
        addTearDown(tester.view.resetPadding);
        await pump(
          tester,
          size: const Size(1920, 1200),
          devicePixelRatio: 1.5,
          playbackHost: true,
        );
        await showControls(tester, first.id);
        final original = timer(tester, first.id);
        final session = original.record!.id;
        expect(
          tester
              .widget<ReaderTimerButton>(find.byType(ReaderTimerButton))
              .compact,
          isFalse,
        );
        tester.view.physicalSize = const Size(1280, 1200);
        // 保留正式窗格的 MediaQuery/FocusScope，只完成缩放首帧。
        await tester.pump();
        expect(
          tester
              .widget<ReaderTimerButton>(find.byType(ReaderTimerButton))
              .compact,
          isTrue,
        );
        final target = tester.getCenter(
          find.byKey(const Key('reading-timer-status')),
        );
        expect((target * 1.5 - const Offset(1154, 84)).distance, lessThan(1));
        final events = <PointerEvent>[];
        void observe(PointerEvent event) {
          if (event is PointerDownEvent || event is PointerUpEvent) {
            events.add(event);
          }
        }

        tester.binding.pointerRouter.addGlobalRoute(observe);
        try {
          const down = Duration(seconds: 5);
          final gesture = await tester.createGesture();
          await gesture.down(target, timeStamp: down);
          await tester.pump(contact);
          await gesture.up(timeStamp: down + contact);
          await tester.pump();
          expect(events, hasLength(2));
          expect(events.last.timeStamp - events.first.timeStamp, contact);
          expect(find.byKey(const Key('reading-timer-toggle')), findsOneWidget);
          expect(timer(tester, first.id), same(original));
          expect(original.record!.id, session);
          expect(opens, {'first': 1});
        } finally {
          tester.binding.pointerRouter.removeGlobalRoute(observe);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('paired reader consumes the top inset only once', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.resetPadding);
    await pump(tester, size: const Size(390, 844));
    await pair(tester);
    final bounds = tester.getRect(
      find.byType(FlowContentViewport).hitTestable(),
    );
    final tabs = tester.getRect(
      find.byKey(const ValueKey('reader-select-second')),
    );
    expect(bounds.top, tabs.bottom);
    expect(bounds.bottom, lessThanOrEqualTo(844 - 34));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'volume keys follow the active pane and release after leaving the workspace',
    (tester) async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        readerAssistanceKey,
        encodeReaderAssistance(
          const ReaderAssistancePreferences(volumeKeys: true),
        ),
      );
      final hardware = MemoryReaderHardwareKeys();
      await pump(tester, hardware: hardware);
      await pair(tester);
      expect(hardware.handlers, hasLength(1));
      final left = navigation(tester, first.id).currentPage;
      final right = navigation(tester, second.id).currentPage;
      hardware.press(ReaderVolumeKey.down);
      await tester.pumpAndSettle();
      expect(navigation(tester, first.id).currentPage, left);
      expect(navigation(tester, second.id).currentPage, right + 1);
      await tester.tap(find.byKey(const ValueKey('reader-select-first')));
      await tester.pumpAndSettle();
      expect(hardware.handlers, hasLength(1));
      hardware.press(ReaderVolumeKey.down);
      await tester.pumpAndSettle();
      expect(navigation(tester, first.id).currentPage, left + 1);
      expect(navigation(tester, second.id).currentPage, right + 1);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(hardware.handlers, isEmpty);
    },
  );

  testWidgets(
    'opt-in linked navigation follows both directions and stops when disabled',
    (tester) async {
      await pump(tester);
      await pair(tester);
      await tester.tap(find.byKey(const ValueKey('reader-select-first')));
      await tester.pumpAndSettle();
      navigation(tester, first.id).onPageSelected(4);
      await tester.pumpAndSettle();
      final independent = navigation(tester, second.id).currentPage;
      expect(independent, 1);
      await tester.tap(find.byKey(const Key('reader-pair-navigation')));
      await tester.pumpAndSettle();
      expect(
        navigation(tester, second.id).currentPage,
        greaterThan(independent),
      );
      final activeDuration = timer(tester, first.id).record!.durationMs;
      final followerDuration = timer(tester, second.id).record!.durationMs;
      await advance(tester, 4);
      expect(timer(tester, first.id).record!.durationMs, activeDuration + 4000);
      expect(timer(tester, second.id).record!.durationMs, followerDuration);
      await tester.tap(find.byKey(const ValueKey('reader-select-second')));
      await tester.pumpAndSettle();
      navigation(tester, second.id).onPageSelected(7);
      await tester.pumpAndSettle();
      expect(navigation(tester, first.id).currentPage, greaterThan(4));
      await tester.tap(find.byKey(const Key('reader-pair-navigation')));
      await tester.pumpAndSettle();
      final unlinked = navigation(tester, first.id).currentPage;
      navigation(tester, second.id).onPageSelected(2);
      await tester.pumpAndSettle();
      expect(navigation(tester, first.id).currentPage, unlinked);
      expect(opens, {'first': 1, 'second': 1});
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  testWidgets(
    'reopens from fresh progress after the launching library is unmounted',
    (tester) async {
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      await pump(
        tester,
        home: ValueListenableBuilder<bool>(
          valueListenable: visible,
          builder: (context, show, _) => Scaffold(
            body: show
                ? CustomScrollView(
                    slivers: [
                      PublicationSliver(
                        publications: const [first],
                        viewMode: PublicationViewMode.cards,
                        selectionMode: false,
                        selectedPublicationIds: const {},
                        onSelectionChanged: (_) {},
                        onSelectionStarted: (_) {},
                      ),
                    ],
                  )
                : const Text('Rebuilt library'),
          ),
        ),
      );
      final index = FlowTextIndex(Session(first.id).document.chapters.single);
      progress.values[first.id] = ReadingProgress(
        publicationId: first.id,
        locator: TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          textRange: index.range(400, 400),
        ),
        updatedAt: DateTime(2026),
      );
      await tester.tap(find.byKey(const ValueKey('publication-card-first')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .initialPosition
            .textRange
            ?.start,
        400,
      );
      visible.value = false;
      await tester.pumpAndSettle();
      final nav = navigation(tester, first.id);
      nav.onPageSelected(4);
      await tester.pumpAndSettle();
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(find.text('Rebuilt library'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final container = ProviderScope.containerOf(
        tester.element(find.text('Rebuilt library')),
      );
      final latest = await container.read(
        readingProgressProvider(first.id).future,
      );
      expect(
        (latest!.locator as TextOffsetLocator).textRange?.start,
        (progress.values[first.id]!.locator as TextOffsetLocator)
            .textRange
            ?.start,
      );
      expect(
        (latest.locator as TextOffsetLocator).textRange!.start,
        greaterThan(400),
      );
    },
  );

  testWidgets('refreshes both library cards after closing a paired workspace', (
    tester,
  ) async {
    await pump(
      tester,
      home: Scaffold(
        body: CustomScrollView(
          slivers: [
            PublicationSliver(
              publications: const [first, second],
              viewMode: PublicationViewMode.cards,
              selectionMode: false,
              selectedPublicationIds: const {},
              onSelectionChanged: (_) {},
              onSelectionStarted: (_) {},
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('publication-card-first')));
    await tester.pumpAndSettle();
    await pair(tester);
    for (final (id, page) in [('first', 3), ('second', 4)]) {
      await tester.tap(find.byKey(ValueKey('reader-select-$id')));
      await tester.pumpAndSettle();
      navigation(tester, id).onPageSelected(page);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
    }
    final saved = Map<String, ReadingProgress>.of(progress.values);
    expect(saved.keys, containsAll([first.id, second.id]));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    for (final book in [first, second]) {
      final card = find.byKey(ValueKey('publication-card-${book.id}'));
      final percentage = (saved[book.id]!.progression! * 100).round();
      expect(
        find.descendant(of: card, matching: find.text('$percentage%')),
        findsOneWidget,
        reason: 'Each book card must read its saved progress on return',
      );
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'focus transfers timing and keys, closing one book retains its companion',
    (tester) async {
      await pump(tester);
      await advance(tester, 4);
      final left = timer(tester, 'first');
      final leftId = left.record!.id;
      await pair(tester);
      expect(identical(timer(tester, 'first'), left), isTrue);
      expect(left.record!.id, leftId);
      final leftDuration = left.record!.durationMs;
      final right = timer(tester, 'second');
      await advance(tester, 4);
      expect(left.record!.durationMs, leftDuration);
      expect(right.record!.durationMs, 4000);
      final leftPage = navigation(tester, 'first').currentPage;
      final rightPage = navigation(tester, 'second').currentPage;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(navigation(tester, 'first').currentPage, leftPage);
      expect(navigation(tester, 'second').currentPage, rightPage + 1);
      await tester.tap(find.byKey(const ValueKey('reader-select-first')));
      await tester.pumpAndSettle();
      await advance(tester, 4);
      expect(left.record!.durationMs, leftDuration + 4000);
      expect(right.timer!.status, ReadingTimerStatus.waiting);
      await tester.tap(find.byKey(const Key('reader-close-active-pane')));
      await tester.pumpAndSettle();
      expect(identical(timer(tester, 'second'), right), isTrue);
      expect(opens, {'first': 1, 'second': 1});
      expect(progress.values.keys, containsAll(['first', 'second']));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'book selection can be cancelled and library failures can be retried',
    (tester) async {
      await pump(tester);
      await showControls(tester, 'first');
      final open = find.byTooltip('Open another book alongside');
      libraryError = true;
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
      libraryError = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('reader-companion-second')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Close').last);
      await tester.pumpAndSettle();
      expect(opens, {'first': 1});
      expect(find.byKey(const Key('reader-close-active-pane')), findsNothing);
    },
  );

  testWidgets(
    'both readers retry their own failed progress on background flush',
    (tester) async {
      await pump(tester);
      await pair(tester);
      progress.fail = true;
      for (final id in ['first', 'second']) {
        await tester.tap(find.byKey(ValueKey('reader-select-$id')));
        await tester.pumpAndSettle();
        navigation(tester, id).onPageSelected(3);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));
      }
      progress.fail = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(progress.values['first']!.progression, greaterThan(0));
      expect(progress.values['second']!.progression, greaterThan(0));
      expect(progress.values['first']!.publicationId, 'first');
      expect(progress.values['second']!.publicationId, 'second');
    },
  );

  testWidgets('reopening a closed book reads its last saved progress', (
    tester,
  ) async {
    await pump(tester);
    await pair(tester);
    await tester.tap(find.byKey(const ValueKey('reader-select-first')));
    await tester.pumpAndSettle();
    navigation(tester, 'first').onPageSelected(4);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    expect(progress.values['first']!.progression, greaterThan(0));
    await tester.tap(find.byKey(const Key('reader-close-active-pane')));
    await tester.pumpAndSettle();
    await pair(tester, from: 'second', to: 'first');
    expect(navigation(tester, 'first').currentPage, greaterThan(1));
    expect(opens['first'], 2);
  });

  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'window $width preserves both instances, manual pause and separate settings',
      (tester) async {
        await pump(tester, size: Size(width, 820));
        await pair(tester);
        final left = timer(tester, 'first');
        final right = timer(tester, 'second');
        right.pause();
        await tester.tap(find.byKey(const ValueKey('reader-select-first')));
        await tester.pumpAndSettle();
        final settings = find.descendant(
          of: pane('first'),
          matching: find.byTooltip('Reading settings'),
        );
        if (settings.hitTestable().evaluate().isEmpty) {
          await showControls(tester, 'first');
        }
        await tester.tap(settings);
        await tester.pumpAndSettle();
        final font = tester.widget<ReaderFontSettings>(
          find.byType(ReaderFontSettings),
        );
        await font.onChanged!(font.preferences.copyWith(fontSize: 26));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Close settings'));
        await tester.pumpAndSettle();
        final container = ProviderScope.containerOf(
          tester.element(pane('first')),
        );
        expect(
          (await container.read(
            effectiveTextReadingPreferencesProvider('first').future,
          )).fontSize,
          26,
        );
        expect(
          (await container.read(
            effectiveTextReadingPreferencesProvider('second').future,
          )).fontSize,
          18,
        );
        tester.view.physicalSize = Size(width == 1280 ? 390 : 1280, 820);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('reader-select-second')));
        await tester.pumpAndSettle();
        expect(identical(timer(tester, 'first'), left), isTrue);
        expect(identical(timer(tester, 'second'), right), isTrue);
        expect(right.timer!.status, ReadingTimerStatus.manualPause);
        expect(opens, {'first': 1, 'second': 1});
        expect(tester.takeException(), isNull);
      },
    );
  }
}
