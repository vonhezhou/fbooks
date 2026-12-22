import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/statistics/reading_statistics.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/statistics/reading_statistics_coordinator.dart';
import 'package:fbooks/application/statistics/reading_timer.dart';
import 'package:fbooks/domain/reading/reader_assistance_preferences.dart';
import 'package:fbooks/features/reader/presentation/reader_assistance.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/features/reader/presentation/reader_statistics.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/memory_reading_statistics.dart';

void main() {
  late MemoryReadingStatistics repository;
  late MemoryReadingStatisticsPreferences preferences;
  late TestReadingStatisticsClock clock;
  late ReadingStatisticsCoordinator coordinator;
  setUp(() {
    repository = MemoryReadingStatistics();
    preferences = MemoryReadingStatisticsPreferences();
    clock = TestReadingStatisticsClock();
    coordinator = ReadingStatisticsCoordinator();
  });
  tearDown(() => repository.close());
  ReaderStatisticsState state(WidgetTester tester) =>
      tester.state<ReaderStatisticsState>(find.byType(ReaderStatistics));
  void position([int index = 0]) => coordinator.position(
    'book',
    ReadingStatisticsPosition(
      key: 'page-$index',
      pageIndex: index,
      pageCount: 10,
    ),
  );
  Future<void> pump(
    WidgetTester tester, {
    ScrollController? scroll,
    bool compact = false,
    bool responsiveToolbar = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          readingStatisticsRepositoryProvider.overrideWithValue(repository),
          readingStatisticsPreferencesRepositoryProvider.overrideWithValue(
            preferences,
          ),
          readingStatisticsClockProvider.overrideWithValue(clock),
          readingStatisticsCoordinatorProvider.overrideWithValue(coordinator),
          libraryPublicationsProvider.overrideWith(
            (ref) => Stream.value(const [
              Publication(
                id: 'book',
                title: '漫长的旅途：沿着海岸线穿过四季的旅行手记.epub',
                format: PublicationFormat.epub,
                source: LibrarySource(
                  id: 'local',
                  kind: LibrarySourceKind.local,
                  name: 'Local',
                ),
              ),
            ]),
          ),
          readerAssistancePreferencesProvider.overrideWith(
            (ref) async => const ReaderAssistancePreferences(),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => scroll != null
                        ? ReaderAssistance(
                            publicationId: 'book',
                            onPrevious: () {},
                            onNext: () {},
                            scrollBy: (distance) {
                              scroll.jumpTo(scroll.offset + distance);
                              return ReaderScrollResult.moved;
                            },
                            child: SingleChildScrollView(
                              controller: scroll,
                              child: const SizedBox(height: 20000),
                            ),
                          )
                        : ReaderStatistics(
                            publicationId: 'book',
                            child: Scaffold(
                              appBar: responsiveToolbar
                                  ? const ReaderToolbar(title: 'Book')
                                  : PreferredSize(
                                      preferredSize: const Size.fromHeight(56),
                                      child: ReaderTimerButton(
                                        compact: compact,
                                      ),
                                    ),
                              body: const Center(child: Text('Content')),
                            ),
                          ),
                  ),
                ),
                child: const Text('Open reader'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open reader'));
    await tester.pumpAndSettle();
    position();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> advance(WidgetTester tester, int seconds) async {
    clock.advance(Duration(seconds: seconds));
    await tester.pump(Duration(seconds: seconds));
    await tester.pump();
  }

  testWidgets('first short timer tap after toolbar resize opens its dialog', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.5;
    tester.view.physicalSize = const Size(1920, 1200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await pump(tester, responsiveToolbar: true);
    final originalState = state(tester);
    final originalSession = originalState.record!.id;
    final button = find.byKey(const Key('reading-timer-status'));
    expect(
      tester.widget<ReaderTimerButton>(find.byType(ReaderTimerButton)).compact,
      isFalse,
    );

    tester.view.physicalSize = const Size(1280, 1200);
    // 只完成窗口变化后的首帧，不用动画全部稳定来掩盖首次点击问题。
    await tester.pump();
    expect(
      tester.widget<ReaderTimerButton>(find.byType(ReaderTimerButton)).compact,
      isTrue,
    );
    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up(timeStamp: const Duration(milliseconds: 50));
    await tester.pump();
    expect(find.byKey(const Key('reading-timer-toggle')), findsOneWidget);
    expect(identical(state(tester), originalState), isTrue);
    expect(state(tester).record!.id, originalSession);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final compact in [true, false]) {
    testWidgets('timer button owns its state description compact=$compact', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        await pump(tester, compact: compact);
        await advance(tester, 5);
        final button = find.byKey(const Key('reading-timer-status'));
        String description() {
          final data = tester.getSemantics(button).getSemanticsData();
          return compact ? data.tooltip : data.label;
        }

        expect(description(), 'Timing 00:05');
        await tester.tap(button);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('reading-timer-toggle')));
        await tester.pump();
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(description(), 'Paused 00:05');
      } finally {
        semantics.dispose();
      }
    });
  }

  testWidgets('timer controls and details preserve the reading viewport', (
    tester,
  ) async {
    await pump(tester);
    final content = find.byType(Scaffold).last;
    final before = tester.getRect(content);
    expect(find.byKey(const Key('reading-timer-bar')), findsNothing);
    await advance(tester, 5);
    expect(tester.getRect(content), before);
    await tester.tap(find.byKey(const Key('reading-timer-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reading-timer-toggle')));
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(tester.getRect(content), before);
    expect(state(tester).timer!.manualPaused, isTrue);
  });

  testWidgets('visible timer, idle recovery and explicit manual resume', (
    tester,
  ) async {
    await pump(tester);
    await advance(tester, 5);
    expect(find.byTooltip('Timing 00:05'), findsOneWidget);
    await tester.tap(find.byKey(const Key('reading-timer-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reading-timer-toggle')));
    await tester.pump();
    expect(state(tester).timer!.status, ReadingTimerStatus.manualPause);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await advance(tester, 400);
    coordinator.activity('book');
    await tester.pump(const Duration(seconds: 1));
    expect(state(tester).record!.durationMs, 5000);
    await tester.tap(find.byKey(const Key('reading-timer-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reading-timer-toggle')));
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    coordinator.activity('book');
    await advance(tester, 5);
    expect(state(tester).record!.durationMs, 10000);
    await advance(tester, 400);
    expect(state(tester).timer!.status, ReadingTimerStatus.idle);
    final duration = state(tester).record!.durationMs;
    coordinator.activity('book');
    await advance(tester, 4);
    expect(state(tester).record!.durationMs, duration + 4000);
  });
  testWidgets('moving auto scroll renews activity and preserves manual pause', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pump(tester, scroll: scroll);
    final assistance = tester.state<ReaderAssistanceState>(
      find.byType(ReaderAssistance),
    );
    assistance.toggleScroll();
    await tester.pump();
    for (var second = 0; second < 310; second++) {
      await advance(tester, 1);
    }
    expect(scroll.offset, greaterThan(0));
    expect(state(tester).timer!.status, ReadingTimerStatus.counting);
    expect(state(tester).record!.durationMs, 310000);
    state(tester).pause();
    final offset = scroll.offset;
    await advance(tester, 5);
    expect(scroll.offset, greaterThan(offset));
    expect(state(tester).record!.durationMs, 310000);
    expect(state(tester).timer!.status, ReadingTimerStatus.manualPause);
    assistance.pause();
  });
  testWidgets(
    'background waits for input and failed saves retry after closing',
    (tester) async {
      await pump(tester);
      await advance(tester, 4);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      await advance(tester, 200);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(state(tester).timer!.status, ReadingTimerStatus.waiting);
      expect(state(tester).record!.durationMs, 4000);
      coordinator.activity('book');
      await advance(tester, 4);
      repository.failSave = true;
      state(tester).pause();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byTooltip('Statistics pending 00:08'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ReaderStatistics)),
      );
      final writer = container.read(readingStatisticsWriterProvider);
      Navigator.of(tester.element(find.byType(ReaderStatistics))).pop();
      await tester.pumpAndSettle();
      // 页面关闭的最终快照仍交给应用级写入队列。
      repository.failSave = false;
      await writer.flush();
      expect(repository.records.values.single.durationMs, 8000);
    },
  );
  testWidgets('clear resets a live timer and preserves a manual pause', (
    tester,
  ) async {
    await pump(tester);
    await advance(tester, 5);
    state(tester).pause();
    await tester.pumpAndSettle();
    final oldId = state(tester).record!.id;
    await repository.clear();
    await tester.pumpAndSettle();
    expect(state(tester).record!.id, isNot(oldId));
    expect(state(tester).record!.durationMs, 0);
    expect(state(tester).timer!.status, ReadingTimerStatus.manualPause);
    await advance(tester, 10);
    expect(state(tester).record!.durationMs, 0);
  });
  Future<void> openTimerSettings(WidgetTester tester) async {
    final settings = find.text('Timer settings');
    await tester.ensureVisible(settings);
    await tester.tap(settings);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'book history excludes the active snapshot but totals count it once',
    (tester) async {
      final yesterday = clock.now.subtract(const Duration(days: 1));
      await repository.save(
        ReadingSessionRecord(
          id: 'previous',
          publicationId: 'book',
          generation: 0,
          startedAt: yesterday,
          updatedAt: yesterday.add(const Duration(minutes: 12)),
          durationMs: 720000,
          pagesRead: 9,
        ),
      );
      await pump(tester);
      await advance(tester, 5);
      await tester.tap(find.byKey(const Key('reading-timer-status')));
      await tester.pumpAndSettle();
      expect(repository.records, hasLength(2));
      expect(find.textContaining('漫长的旅途'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('00:05'),
        ),
        findsOneWidget,
      );
      expect(find.text('12:00'), findsOneWidget);
      expect(find.text('Total 12:05  ·  10 page visits'), findsOneWidget);
      expect(find.byKey(const Key('reading-idle-timeout')), findsNothing);
    },
  );

  testWidgets('failed timeout save keeps the committed choice and retries', (
    tester,
  ) async {
    await pump(tester);
    await advance(tester, 4);
    await tester.tap(find.byKey(const Key('reading-timer-status')));
    await tester.pumpAndSettle();
    await openTimerSettings(tester);
    preferences.failSave = true;
    await tester.tap(find.byKey(const Key('reading-idle-timeout')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 minutes').last);
    await tester.pumpAndSettle();
    expect(preferences.value.idleMinutes, 5);
    expect(
      tester
          .widget<DropdownButton<int>>(
            find.byKey(const Key('reading-idle-timeout')),
          )
          .value,
      5,
    );
    expect(
      find.text('Statistics operation failed. Try again.'),
      findsOneWidget,
    );
    preferences.failSave = false;
    await tester.tap(find.byKey(const Key('reading-idle-timeout')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 minutes').last);
    await tester.pumpAndSettle();
    expect(preferences.value.idleMinutes, 2);
  });
  testWidgets(
    'unavailable preferences expose retry without preventing reading',
    (tester) async {
      preferences.failLoad = true;
      await pump(tester);
      expect(find.text('Content'), findsOneWidget);
      expect(find.byTooltip('Statistics unavailable 00:00'), findsOneWidget);
      preferences.failLoad = false;
      await tester.tap(find.byKey(const Key('reading-timer-status')));
      await tester.pumpAndSettle();
      await advance(tester, 4);
      expect(state(tester).record!.durationMs, 4000);
    },
  );

  testWidgets(
    'clear confirmation supports cancellation and resets the active record',
    (tester) async {
      await pump(tester);
      await advance(tester, 5);
      final oldId = state(tester).record!.id;
      await tester.tap(find.byKey(const Key('reading-timer-status')));
      await tester.pumpAndSettle();
      await openTimerSettings(tester);
      final clear = find.byKey(const Key('reading-statistics-clear'));
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repository.records.containsKey(oldId), true);
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('reading-statistics-clear-confirm')),
      );
      await tester.pumpAndSettle();
      expect(repository.records, isEmpty);
      expect(state(tester).record!.id, isNot(oldId));
      expect(state(tester).record!.generation, 1);
    },
  );

  for (final size in [
    const Size(390, 760),
    const Size(800, 1000),
    const Size(1280, 820),
  ]) {
    testWidgets('status, configuration and history fit $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await pump(tester);
      await advance(tester, 5);
      await tester.tap(find.byKey(const Key('reading-timer-status')));
      await tester.pumpAndSettle();
      expect(state(tester).timer!.status, ReadingTimerStatus.waiting);
      await openTimerSettings(tester);
      final dropdown = find.byKey(const Key('reading-idle-timeout'));
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 minutes').last);
      await tester.pumpAndSettle();
      expect(preferences.value.idleMinutes, 2);
      await tester.ensureVisible(find.text('Timer settings'));
      await tester.tap(find.text('Timer settings'));
      await tester.pumpAndSettle();
      expect(find.text('Pause after 2 min'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
