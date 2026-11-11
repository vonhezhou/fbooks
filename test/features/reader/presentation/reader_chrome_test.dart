import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_controller.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
      await tester.tapAt(const Offset(100, 100));
      expect(taps, 1);
      expect(childTaps, 1);
      await tester.dragFrom(const Offset(100, 100), const Offset(100, 0));
      expect(taps, 1);
      final hold = await tester.startGesture(const Offset(100, 100));
      await tester.pump(const Duration(milliseconds: 500));
      await hold.up(timeStamp: const Duration(milliseconds: 500));
      expect(taps, 1);
      final first = await tester.startGesture(
        const Offset(100, 100),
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
      await tester.tapAt(const Offset(100, 100));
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

  testWidgets('fits desktop reading actions in a phone-sized window', (
    tester,
  ) async {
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
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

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
