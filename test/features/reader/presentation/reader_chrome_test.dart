import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:fbooks/app/window/window_controller.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'display preference updates serialize changes and recover after failure',
    () async {
      final repository = _DisplayPreferencesRepository();
      final container = ProviderContainer(
        overrides: [
          readerDisplayPreferencesRepositoryProvider.overrideWithValue(
            repository,
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(readerDisplayPreferencesProvider.future);
      final controller = container.read(
        readerDisplayPreferencesProvider.notifier,
      );
      await Future.wait([
        controller.save(
          (value) => value.copyWith(pageCurlRenderer: PageCurlRenderer.shader),
        ),
        controller.save((value) => value.copyWith(showTimeInFullscreen: true)),
      ]);
      expect(repository.preferences.pageCurlRenderer, PageCurlRenderer.shader);
      expect(repository.preferences.showTimeInFullscreen, isTrue);
      repository.fail = true;
      await expectLater(
        controller.save(
          (value) => value.copyWith(pageCurlRenderer: PageCurlRenderer.mesh),
        ),
        throwsStateError,
      );
      repository.fail = false;
      await controller.save(
        (value) => value.copyWith(showTimeInFullscreen: false),
      );
      expect(repository.preferences.pageCurlRenderer, PageCurlRenderer.shader);
      expect(repository.preferences.showTimeInFullscreen, isFalse);
    },
  );

  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'renderer selection preserves clock and retries saves at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repository = _DisplayPreferencesRepository()
          ..preferences = const ReaderDisplayPreferences(
            showTimeInFullscreen: true,
          );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              readerDisplayPreferencesRepositoryProvider.overrideWithValue(
                repository,
              ),
            ],
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(
                body: SizedBox(
                  width: 360,
                  child: Column(
                    children: [
                      ReaderCurlRendererSetting(),
                      ReaderTimeSetting(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        repository.fail = true;
        await tester.tap(find.text('Shader'));
        await tester.pumpAndSettle();
        expect(repository.preferences.pageCurlRenderer, PageCurlRenderer.mesh);
        repository.fail = false;
        await tester.tap(find.text('Shader'));
        await tester.pumpAndSettle();
        expect(
          repository.preferences.pageCurlRenderer,
          PageCurlRenderer.shader,
        );
        expect(repository.preferences.showTimeInFullscreen, isTrue);
        await tester.tap(find.byKey(const Key('reader-show-time-setting')));
        await tester.pumpAndSettle();
        expect(
          repository.preferences.pageCurlRenderer,
          PageCurlRenderer.shader,
        );
        expect(repository.preferences.showTimeInFullscreen, isFalse);
        await tester.tap(find.text('Mesh'));
        await tester.pumpAndSettle();
        expect(repository.preferences.pageCurlRenderer, PageCurlRenderer.mesh);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final width in [390.0, 800.0, 1200.0]) {
    for (final rtl in [false, true]) {
      testWidgets(
        'three tap zones map physical sides with rtl=$rtl at $width',
        (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 844));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          var previous = 0, next = 0, toggles = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: ReaderTapRegion(
                rightToLeft: rtl,
                onTap: () => toggles++,
                onPrevious: () => previous++,
                onNext: () => next++,
                child: const SizedBox.expand(),
              ),
            ),
          );
          await tester.tapAt(Offset(width / 6, 300));
          await tester.pump(kDoubleTapTimeout);
          expect(previous, rtl ? 0 : 1);
          expect(next, rtl ? 1 : 0);
          expect(toggles, 0);
          await tester.tapAt(Offset(width / 2, 300));
          await tester.pump(kDoubleTapTimeout);
          expect(toggles, 1);
          await tester.tapAt(Offset(width * 5 / 6, 300));
          await tester.pump(kDoubleTapTimeout);
          expect(previous, 1);
          expect(next, 1);
          expect(toggles, 1);
        },
      );
    }
  }

  for (final width in [390.0, 800.0, 1200.0]) {
    testWidgets(
      'clock header stays clear of content and preserves its size at $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final repository = _DisplayPreferencesRepository()
          ..preferences = const ReaderDisplayPreferences(
            showTimeInFullscreen: true,
          );
        var controlsVisible = false;
        late StateSetter update;
        const contentKey = Key('clock-inset-content');
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              readerDisplayPreferencesRepositoryProvider.overrideWithValue(
                repository,
              ),
            ],
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 844),
                  padding: const EdgeInsets.only(top: 59, bottom: 34),
                  textScaler: const TextScaler.linear(2),
                ),
                child: StatefulBuilder(
                  builder: (context, setState) {
                    update = setState;
                    return Scaffold(
                      body: Stack(
                        fit: StackFit.expand,
                        children: [
                          const Positioned.fill(
                            child: ReaderClockContentInset(
                              child: ColoredBox(
                                key: contentKey,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const ReaderFullscreenClock(),
                          Align(
                            alignment: Alignment.topCenter,
                            child: ReaderClockContentInset(
                              child: ReaderControlsVisibility(
                                visible: controlsVisible,
                                child: const ColoredBox(
                                  key: Key('clock-test-toolbar'),
                                  color: Colors.blue,
                                  child: SizedBox(
                                    height: 64,
                                    width: double.infinity,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final bounds = tester.getRect(find.byKey(contentKey));
        final clock = tester.getRect(
          find.byKey(const Key('reader-fullscreen-clock')),
        );
        expect(clock.top, greaterThanOrEqualTo(59));
        expect(clock.center.dx, closeTo(width / 2, 0.01));
        expect(clock.bottom, lessThan(bounds.top));
        expect(bounds.bottom, 844);
        update(() => controlsVisible = true);
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byKey(contentKey)), bounds);
        expect(
          tester.getRect(find.byKey(const Key('clock-test-toolbar'))).top,
          greaterThan(clock.bottom),
        );
        expect(
          tester.getRect(find.byKey(const Key('reader-fullscreen-clock'))),
          clock,
        );
        await tester.pumpWidget(const SizedBox());
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'selection menu down stays consumed after the action clears selection',
    (tester) async {
      var selected = true;
      var turns = 0;
      var controls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ReaderTapRegion(
            onTap: () => controls++,
            onPrevious: () => turns++,
            child: StatefulBuilder(
              builder: (context, setState) => Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (_) {
                  if (selected) ReaderTapRegion.consumePointerDown(context);
                },
                child: selected
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: 180,
                          height: 80,
                          child: TextButton(
                            key: const Key('selection-save'),
                            onPressed: () => setState(() => selected = false),
                            child: const Text('Save highlight'),
                          ),
                        ),
                      )
                    : const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('selection-save')));
      await tester.pump(kDoubleTapTimeout);
      expect(selected, isFalse);
      expect(turns, 0);
      expect(controls, 0);
      await tester.tapAt(const Offset(100, 300));
      await tester.pump(kDoubleTapTimeout);
      expect(turns, 1);
    },
  );

  testWidgets('selection consumption cancels a pending single tap', (
    tester,
  ) async {
    var turns = 0;
    late BuildContext bodyContext;
    await tester.pumpWidget(
      MaterialApp(
        home: ReaderTapRegion(
          onTap: () {},
          onPrevious: () => turns++,
          child: Builder(
            builder: (context) {
              bodyContext = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    await tester.tapAt(const Offset(100, 300));
    await tester.pump(const Duration(milliseconds: 100));
    ReaderTapRegion.consumeTap(bodyContext);
    await tester.pump(kDoubleTapTimeout);
    expect(turns, 0);
  });

  testWidgets('body links consume a side tap before region navigation', (
    tester,
  ) async {
    var turns = 0, links = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ReaderTapRegion(
          onTap: () {},
          onNext: () => turns++,
          onPrevious: () => turns++,
          child: Builder(
            builder: (context) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                ReaderTapRegion.consumeTap(context);
                links++;
              },
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(const Offset(100, 300));
    await tester.pump(kDoubleTapTimeout);
    expect(links, 1);
    expect(turns, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'clock setting shows time in windowed and fullscreen modes and retries failed saves',
    (tester) async {
      final repository = _DisplayPreferencesRepository();
      final window = _WindowController();
      addTearDown(window.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readerDisplayPreferencesRepositoryProvider.overrideWithValue(
              repository,
            ),
            appWindowControllerProvider.overrideWithValue(window),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: Stack(
                children: [
                  ReaderFullscreenClock(),
                  Align(
                    alignment: Alignment.topLeft,
                    child: ReaderTimeSetting(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final clock = find.byKey(const Key('reader-fullscreen-clock'));
      final setting = find.byKey(const Key('reader-show-time-setting'));
      expect(clock, findsNothing);
      repository.fail = true;
      await tester.tap(setting);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(setting).value, isFalse);
      expect(clock, findsNothing);
      repository.fail = false;
      await tester.tap(setting);
      await tester.pumpAndSettle();
      expect(repository.preferences.showTimeInFullscreen, isTrue);
      expect(clock, findsOneWidget);
      await window.setFullScreen(true);
      await tester.pumpAndSettle();
      expect(clock, findsOneWidget);
      await window.setFullScreen(false);
      await tester.pumpAndSettle();
      expect(clock, findsOneWidget);
      await tester.tap(setting);
      await tester.pumpAndSettle();
      expect(clock, findsNothing);
      expect(repository.preferences.showTimeInFullscreen, isFalse);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'shared reader overlays absorb taps and release focus when hidden',
    (tester) async {
      var visible = false;
      var bodyTaps = 0;
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: Stack(
                children: [
                  Positioned.fill(
                    child: ReaderTapRegion(
                      onTap: () => setState(() {
                        bodyTaps++;
                        visible = !visible;
                      }),
                      child: const ColoredBox(color: Colors.white),
                    ),
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: ReaderControlsVisibility(
                      visible: visible,
                      visibilityKey: const Key('test-reader-overlay-opacity'),
                      child: SizedBox(
                        height: 72,
                        child: Center(
                          child: SizedBox(
                            width: 120,
                            child: TextField(focusNode: focus),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.byType(TextField).hitTestable(), findsNothing);
      await tester.tapAt(const Offset(300, 300));
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      final opacity = tester.widget<AnimatedOpacity>(
        find.byKey(const Key('test-reader-overlay-opacity')),
      );
      expect(opacity.opacity, 1);
      expect(opacity.duration, const Duration(milliseconds: 250));
      await tester.tapAt(const Offset(16, 20));
      await tester.pumpAndSettle();
      expect(bodyTaps, 1);
      expect(visible, isTrue);
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      await tester.tapAt(const Offset(300, 300));
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
      expect(visible, isFalse);
      expect(focus.hasFocus, isFalse);
      expect(find.byType(TextField).hitTestable(), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reading taps coexist with child gestures and ignore drag, long press and multiple pointers',
    (tester) async {
      var taps = 0;
      var childTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ReaderTapRegion(
            onTap: () => taps++,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => childTaps++,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(kDoubleTapTimeout);
      expect(taps, 1);
      expect(childTaps, 1);
      await tester.dragFrom(const Offset(400, 300), const Offset(100, 0));
      expect(taps, 1);
      final hold = await tester.startGesture(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 500));
      await hold.up(timeStamp: const Duration(milliseconds: 500));
      expect(taps, 1);
      final first = await tester.startGesture(
        const Offset(400, 300),
        pointer: 1,
      );
      final second = await tester.startGesture(
        const Offset(200, 100),
        pointer: 2,
      );
      final third = await tester.startGesture(
        const Offset(300, 100),
        pointer: 3,
      );
      await third.up();
      await second.up();
      await first.up();
      expect(taps, 1);
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(kDoubleTapTimeout);
      expect(taps, 2);
    },
  );

  testWidgets(
    'double tap keeps single taps distinct and filters long presses and multiple pointers',
    (tester) async {
      var taps = 0;
      var doubleTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ReaderTapRegion(
            onTap: () => taps++,
            onDoubleTap: () => doubleTaps++,
            child: const SizedBox.expand(),
          ),
        ),
      );
      const point = Offset(400, 300);
      await tester.tapAt(point);
      await tester.pump(kDoubleTapTimeout);
      expect(taps, 1);
      await tester.tapAt(point);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(point);
      await tester.pump(kDoubleTapTimeout);
      expect(taps, 1);
      expect(doubleTaps, 1);
      final hold = await tester.startGesture(point);
      await tester.pump(const Duration(milliseconds: 400));
      await hold.up(timeStamp: const Duration(milliseconds: 400));
      await tester.pump(kDoubleTapTimeout);
      expect(taps, 1);
      final first = await tester.startGesture(point, pointer: 1);
      final second = await tester.startGesture(
        point + const Offset(100, 0),
        pointer: 2,
      );
      await second.up();
      await first.up();
      await tester.pump(kDoubleTapTimeout);
      expect(taps, 1);
      expect(doubleTaps, 1);
      await tester.tapAt(point);
      await tester.pump(kDoubleTapTimeout);
      expect(taps, 2);
    },
  );

  testWidgets(
    'fullscreen updates controls and closing the reader leaves fullscreen',
    (tester) async {
      final window = _WindowController();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appWindowControllerProvider.overrideWithValue(window)],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => const Scaffold(
                        appBar: ReaderToolbar(
                          title: 'Reading',
                          actions: [ReaderFullscreenButton()],
                        ),
                        body: Text('Book content'),
                      ),
                    ),
                  ),
                  child: const Text('Open book'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open book'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('window-close')), findsOneWidget);

      await tester.tap(find.byTooltip('Enter full screen'));
      await tester.pumpAndSettle();
      expect(window.isFullScreen, isTrue);
      expect(find.byTooltip('Exit full screen'), findsOneWidget);
      expect(find.byKey(const Key('window-close')), findsNothing);
      expect(find.text('Book content'), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(window.isFullScreen, isFalse);
      expect(window.fullScreenRequests, [true, false]);
      expect(find.text('Open book'), findsOneWidget);
      expect(find.text('Book content'), findsNothing);

      await tester.tap(find.text('Open book'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Enter full screen'));
      await tester.pumpAndSettle();
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(window.isFullScreen, isFalse);
      expect(window.fullScreenRequests, [true, false, true, false]);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  for (final width in [320.0, 390.0, 800.0]) {
    testWidgets(
      'multiple reading actions fit a compact desktop toolbar at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appWindowControllerProvider.overrideWithValue(
                _WindowController(),
              ),
            ],
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                appBar: ReaderToolbar(
                  title: 'A book',
                  readingActions: [
                    for (var i = 0; i < 5; i++)
                      ReaderToolbarAction(
                        label: 'Action $i',
                        onPressed: () {},
                        icon: Icons.bookmark_outline,
                      ),
                  ],
                  actions: [
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.settings_outlined),
                    ),
                  ],
                ),
                body: const Text('Content'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (width < 600) {
          await tester.tap(find.byTooltip('Reading actions'));
          await tester.pumpAndSettle();
          for (var i = 0; i < 5; i++) {
            expect(find.text('Action $i').hitTestable(), findsOneWidget);
          }
        } else {
          for (var i = 0; i < 5; i++) {
            expect(find.byTooltip('Action $i').hitTestable(), findsOneWidget);
          }
        }
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  }

  testWidgets(
    'fits desktop reading actions in a phone-sized window',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appWindowControllerProvider.overrideWithValue(_WindowController()),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              appBar: ReaderToolbar(
                title: 'A long publication title',
                progress: const Text('Chapter 1 / 100'),
                leadingActions: [
                  IconButton(onPressed: () {}, icon: const Icon(Icons.menu)),
                ],
                actions: [
                  const ReaderFullscreenButton(),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('window-close')), findsOneWidget);
      expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
      expect(find.text('Chapter 1 / 100'), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.macOS,
    }),
  );

  testWidgets('does not expose a fullscreen action without window support', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            appBar: ReaderToolbar(
              title: 'Reading',
              actions: [ReaderFullscreenButton()],
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.fullscreen), findsNothing);
  });

  testWidgets('page input rejects invalid positions and follows page changes', (
    tester,
  ) async {
    int? selected;
    Widget navigation(int current) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        bottomNavigationBar: ReaderPageNavigation(
          currentPage: current,
          pageCount: 9,
          onPageSelected: (page) => selected = page,
        ),
      ),
    );
    await tester.pumpWidget(navigation(2));
    final input = find.byKey(const Key('reader-page-input'));
    for (final value in ['0', '10', '']) {
      await tester.enterText(input, value);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(selected, isNull);
      expect(tester.widget<TextField>(input).controller!.text, '2');
    }
    await tester.enterText(input, '7');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(selected, 7);

    await tester.pumpWidget(navigation(8));
    expect(tester.widget<TextField>(input).controller!.text, '8');
  });
}

class _WindowController extends NoopWindowController {
  final fullScreenRequests = <bool>[];
  var _fullScreen = false;

  @override
  bool get canFullScreen => true;

  @override
  bool get isFullScreen => _fullScreen;

  @override
  Future<void> setFullScreen(bool value) async {
    fullScreenRequests.add(value);
    _fullScreen = value;
    notifyListeners();
  }
}

class _DisplayPreferencesRepository
    implements ReaderDisplayPreferencesRepository {
  var preferences = const ReaderDisplayPreferences();
  bool fail = false;
  @override
  Future<ReaderDisplayPreferences> load() async => preferences;
  @override
  Future<void> save(ReaderDisplayPreferences value) async {
    if (fail) throw StateError('Preferences unavailable');
    preferences = value;
  }
}
