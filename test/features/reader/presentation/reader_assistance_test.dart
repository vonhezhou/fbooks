import '../../../support/memory_reader_hardware_keys.dart';

import 'package:fbooks/domain/reading/reader_hardware_keys.dart';

import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/reading/reader_assistance_preferences.dart';
import 'package:fbooks/features/reader/presentation/reader_assistance.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class AssistanceRepository implements ReaderAssistancePreferencesRepository {
  ReaderAssistancePreferences value = const ReaderAssistancePreferences();
  bool fail = false;
  bool failLoad = false;
  Completer<void>? gate;
  @override
  Future<ReaderAssistancePreferences> load() async {
    if (failLoad) throw StateError('read failure');
    return value;
  }

  @override
  Future<void> save(ReaderAssistancePreferences next) async {
    await gate?.future;
    if (fail) throw StateError('write failure');
    value = next;
  }
}

void main() {
  late MemoryReaderHardwareKeys hardware;
  late AssistanceRepository repository;
  int previous = 0;
  int next = 0;
  double distance = 0;
  ReaderScrollResult result = ReaderScrollResult.moved;
  setUp(() {
    hardware = MemoryReaderHardwareKeys();
    repository = AssistanceRepository();
    previous = 0;
    next = 0;
    distance = 0;
    result = ReaderScrollResult.moved;
  });
  ReaderAssistanceState state(WidgetTester tester) =>
      tester.state<ReaderAssistanceState>(find.byType(ReaderAssistance));
  Future<void> pump(
    WidgetTester tester, {
    bool scroll = true,
    Object? layout,
    bool rtl = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          readerAssistanceRepositoryProvider.overrideWithValue(repository),
          readerHardwareKeysProvider.overrideWithValue(hardware),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ReaderAssistance(
            layoutIdentity: layout,
            rightToLeft: rtl,
            onPrevious: () => previous++,
            onNext: () => next++,
            scrollBy: scroll
                ? (value) {
                    distance += value;
                    return result;
                  }
                : null,
            child: Scaffold(
              body: Column(
                children: [
                  const ReaderToolbar(title: 'Assistance'),
                  TextField(key: const Key('input')),
                  const Expanded(child: SizedBox.expand()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Reading assistance and keys'));
    await tester.pumpAndSettle();
  }

  Future<void> start(WidgetTester tester) async {
    await open(tester);
    final button = find.byKey(const Key('reader-auto-start'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets(
    'volume keys are opt-in, release for panels and editing, and resume on return',
    (tester) async {
      await pump(tester);
      hardware.press(ReaderVolumeKey.down);
      expect(next, 0);
      await open(tester);
      final setting = find.byKey(const Key('reader-volume-keys'));
      await tester.ensureVisible(setting);
      await tester.tap(setting);
      await tester.pumpAndSettle();
      expect(repository.value.volumeKeys, true);
      expect(hardware.handlers, isEmpty);
      Navigator.of(tester.element(setting)).pop();
      await tester.pumpAndSettle();
      hardware.press(ReaderVolumeKey.down);
      hardware.press(ReaderVolumeKey.up);
      expect(next, 1);
      expect(previous, 1);
      await tester.tap(find.byKey(const Key('input')));
      await tester.pumpAndSettle();
      expect(hardware.handlers, isEmpty);
      tester.binding.focusManager.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(hardware.handlers, hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(hardware.handlers, isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      hardware.press(ReaderVolumeKey.down);
      expect(next, 2);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(hardware.handlers, isEmpty);
    },
  );

  testWidgets('default navigation honors RTL and text editing owns its keys', (
    tester,
  ) async {
    await pump(tester, rtl: true);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(next, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    expect(previous, 1);
    await tester.tap(find.byKey(const Key('input')));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    expect(previous, 1);
    expect(repository.value.ruler, false);
  });
  testWidgets('manual input and backgrounding pause without automatic resume', (
    tester,
  ) async {
    await pump(tester);
    await start(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(distance, greaterThan(0));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(state(tester).running, false);
    final stopped = distance;
    await tester.pump(const Duration(seconds: 1));
    expect(distance, stopped);
    state(tester).toggleScroll();
    await tester.pump(const Duration(milliseconds: 100));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(state(tester).running, false);
    state(tester).toggleScroll();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('input')));
    await tester.pump();
    expect(state(tester).running, false);
  });
  testWidgets('opening a modal and reaching the end stop auto scroll', (
    tester,
  ) async {
    await pump(tester);
    await start(tester);
    final context = tester.element(find.byType(ReaderAssistance));
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(content: Text('Panel')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(state(tester).running, false);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    result = ReaderScrollResult.end;
    state(tester).toggleScroll();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(state(tester).running, false);
  });
  testWidgets('mode and layout changes pause and paged mode disables start', (
    tester,
  ) async {
    await pump(tester, layout: 1);
    state(tester).toggleScroll();
    await tester.pump(const Duration(milliseconds: 100));
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pump();
    expect(state(tester).running, false);
    await pump(tester, scroll: false, layout: 2);
    expect(state(tester).running, false);
    await open(tester);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('reader-auto-start')))
          .onPressed,
      isNull,
    );
  });
  testWidgets('failed preferences keep committed state and can retry', (
    tester,
  ) async {
    await pump(tester);
    await open(tester);
    repository.fail = true;
    await tester.tap(find.byKey(const Key('reader-ruler-toggle')));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not save assistance settings. Try again.'),
      findsOneWidget,
    );
    expect(repository.value.ruler, false);
    repository.fail = false;
    await tester.tap(find.byKey(const Key('reader-ruler-toggle')));
    await tester.pumpAndSettle();
    expect(repository.value.ruler, true);
    expect(find.byKey(const Key('reader-ruler')), findsOneWidget);
  });
  testWidgets('chords replace default keys and repeats do not toggle twice', (
    tester,
  ) async {
    repository.value = ReaderAssistancePreferences(
      shortcuts: {
        ReaderCommand.next: [
          ReaderShortcut(LogicalKeyboardKey.keyN.keyId, control: true),
        ],
        ReaderCommand.ruler: [ReaderShortcut(LogicalKeyboardKey.keyT.keyId)],
      },
    );
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(next, 0);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(next, 1);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyT);
    await tester.pumpAndSettle();
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.keyT);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyT);
    await tester.pumpAndSettle();
    expect(repository.value.ruler, true);
  });
  testWidgets(
    'key capture rejects conflicts, saves a chord and resets defaults',
    (tester) async {
      await pump(tester);
      await open(tester);
      final action = find.widgetWithText(ListTile, 'Next page');
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This key is assigned to another reading action. Choose another key.',
        ),
        findsOneWidget,
      );
      expect(repository.value.shortcuts, isEmpty);
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(repository.value.shortcuts[ReaderCommand.next], [
        ReaderShortcut(LogicalKeyboardKey.keyN.keyId, control: true),
      ]);
      expect(next, 0);
      await tester.ensureVisible(find.text('Reset reading keys'));
      await tester.tap(find.text('Reset reading keys'));
      await tester.pumpAndSettle();
      expect(repository.value.shortcuts, isEmpty);
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(repository.value.shortcuts[ReaderCommand.next], [
        ReaderShortcut(LogicalKeyboardKey.enter.keyId),
      ]);
    },
  );

  testWidgets('load failure exposes retry and protects settings', (
    tester,
  ) async {
    repository.failLoad = true;
    await pump(tester);
    await open(tester);
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('reader-ruler-toggle')))
          .onChanged,
      isNull,
    );
    repository.failLoad = false;
    await tester.tap(
      find.text('Could not load reading preferences. Tap to retry.'),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('reader-ruler-toggle')))
          .onChanged,
      isNotNull,
    );
  });

  testWidgets(
    'queued writes preserve both changes when a save finishes after disposal',
    (tester) async {
      await pump(tester);
      repository.gate = Completer<void>();
      final first = state(tester).save((value) => value.copyWith(ruler: true));
      final second = state(tester).save((value) => value.copyWith(focus: true));
      await tester.pumpWidget(const SizedBox());
      repository.gate!.complete();
      await first;
      await second;
      expect(repository.value.ruler, true);
      expect(repository.value.focus, true);
    },
  );

  testWidgets(
    'scroll failures stop the ticker and present recoverable feedback',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readerAssistanceRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ReaderAssistance(
              onPrevious: () {},
              onNext: () {},
              scrollBy: (_) => throw StateError('scroll failure'),
              child: const Scaffold(body: SizedBox.expand()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      state(tester).toggleScroll();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(state(tester).running, false);
      expect(
        find.text('Scrolling failed. Start again to retry.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'configured reading chords take precedence over content shortcuts',
    (tester) async {
      repository.value = ReaderAssistancePreferences(
        shortcuts: {
          ReaderCommand.next: [
            ReaderShortcut(LogicalKeyboardKey.keyN.keyId, control: true),
          ],
        },
      );
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var contentCalls = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readerAssistanceRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ReaderAssistance(
              onPrevious: () {},
              onNext: () => next++,
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(
                    LogicalKeyboardKey.keyN,
                    control: true,
                  ): () =>
                      contentCalls++,
                },
                child: Focus(
                  focusNode: focus,
                  child: const Scaffold(body: SizedBox.expand()),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(next, 1);
      expect(contentCalls, 0);
    },
  );

  test(
    'explicit navigation survives direction changes without duplicate aliases',
    () {
      final left = ReaderShortcut(LogicalKeyboardKey.arrowLeft.keyId);
      final value = ReaderAssistancePreferences(
        shortcuts: {
          ReaderCommand.previous: [left],
        },
      );
      final keys = readerShortcuts(value, rightToLeft: true);
      expect(keys[ReaderCommand.previous], [left]);
      expect(keys[ReaderCommand.next], isNot(contains(left)));
      expect(
        keys[ReaderCommand.next],
        contains(ReaderShortcut(LogicalKeyboardKey.pageDown.keyId)),
      );
    },
  );

  for (final size in [
    const Size(390, 760),
    const Size(800, 1000),
    const Size(1280, 820),
  ]) {
    testWidgets('settings and overlays fit $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      repository.value = const ReaderAssistancePreferences(
        ruler: true,
        focus: true,
      );
      await pump(tester);
      // 窄窗口阅读动作收拢到统一菜单。
      if (size.width < 800) {
        await tester.tap(find.byTooltip('Reading actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reading assistance and keys'));
        await tester.pumpAndSettle();
      } else {
        await open(tester);
      }
      await tester.ensureVisible(find.text('Reset reading keys'));
      expect(tester.takeException(), isNull);
    });
  }
}
