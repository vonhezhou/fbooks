import 'dart:async';

import 'package:fbooks/features/reader/presentation/reader_contents_panel.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('settings slider endpoints avoid system back edges at $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      tester.view.systemGestureInsets = const FakeViewPadding(
        left: 30,
        right: 42,
      );
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetSystemGestureInsets);
      var value = 0.0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => showReaderPanel(
                  context,
                  desktopKey: const Key('gesture-settings-panel'),
                  child: StatefulBuilder(
                    builder: (context, setState) => ReaderSettingsPanel(
                      surfaceKey: const Key('gesture-settings-surface'),
                      readingMode: const SizedBox.shrink(),
                      pageLayout: const SizedBox.shrink(),
                      background: const SizedBox.shrink(),
                      timeSetting: const SizedBox.shrink(),
                      children: [
                        Slider(
                          value: value,
                          divisions: 12,
                          onChanged: (next) => setState(() => value = next),
                        ),
                      ],
                    ),
                  ),
                ),
                child: const Text('Open settings'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      final slider = find.byType(Slider);
      final rect = tester.getRect(slider);
      // 整个控件避开系统手势带，两端的滑柄才有可靠的拖动起点。
      expect(rect.left, greaterThanOrEqualTo(30));
      expect(rect.right, lessThanOrEqualTo(width - 42));
      await tester.dragFrom(
        rect.centerLeft + const Offset(4, 0),
        Offset(rect.width - 8, 0),
      );
      await tester.pumpAndSettle();
      expect(value, closeTo(1, .001));
      await tester.dragFrom(
        rect.centerRight - const Offset(4, 0),
        Offset(8 - rect.width, 0),
      );
      await tester.pumpAndSettle();
      expect(value, closeTo(0, .001));
      expect(find.byKey(const Key('gesture-settings-surface')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [390.0, 1200.0]) {
    testWidgets(
      'contents keeps its frame and close action while loading at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final load = Completer<void>();
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => showReaderPanel(
                      context,
                      panel: ReaderPanel.contents,
                      desktopKey: const Key('loading-desktop-panel'),
                      child: FutureBuilder<void>(
                        future: load.future,
                        builder: (context, snapshot) => ReaderContentsPanel(
                          key: const Key('loading-contents'),
                          loading:
                              snapshot.connectionState != ConnectionState.done,
                          itemCount: 1,
                          itemBuilder: (context, index) =>
                              const ListTile(title: Text('Chapter one')),
                        ),
                      ),
                    ),
                    child: const Text('Open contents'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open contents'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        final rect = tester.getRect(find.byKey(const Key('loading-contents')));
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(
          find.byTooltip('Close table of contents').hitTestable(),
          findsOneWidget,
        );
        load.complete();
        await tester.pumpAndSettle();
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Chapter one'), findsOneWidget);
        expect(tester.getRect(find.byKey(const Key('loading-contents'))), rect);
        await tester.tap(find.byTooltip('Close table of contents'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('loading-contents')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('tall windows keep panels bounded inside the safe area', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.padding = const FakeViewPadding(top: 28, bottom: 20);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => showReaderPanel(
                context,
                desktopKey: const Key('bounded-panel'),
                child: const Material(
                  child: SingleChildScrollView(child: SizedBox(height: 2000)),
                ),
              ),
              child: const Text('Open panel'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open panel'));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byKey(const Key('bounded-panel')));
    expect(rect.height, 840);
    expect(rect.top, greaterThanOrEqualTo(28 + 32));
    expect(rect.bottom, lessThanOrEqualTo(1400 - 20 - 32));
    expect(tester.takeException(), isNull);
  });

  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'panels dim the whole window from a nested navigator at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const SizedBox(height: 80),
                  Expanded(
                    child: Navigator(
                      onGenerateRoute: (_) => MaterialPageRoute<void>(
                        builder: (context) => Center(
                          child: FilledButton(
                            onPressed: () => showReaderPanel(
                              context,
                              desktopKey: const Key('nested-panel'),
                              child: const Material(
                                child: SizedBox(
                                  key: Key('long-compact-panel'),
                                  height: 2000,
                                ),
                              ),
                            ),
                            child: const Text('Open panel'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open panel'));
        await tester.pumpAndSettle();
        final barrier = find.byWidgetPredicate(
          (widget) => widget is ModalBarrier && widget.color == Colors.black45,
        );
        expect(tester.getRect(barrier), Rect.fromLTWH(0, 0, width, 844));
        final rect = tester.getRect(
          find.byKey(const Key('long-compact-panel')),
        );
        expect(rect.top, greaterThanOrEqualTo(width < 600 ? 84 : 32));
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('long-compact-panel')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final width in [390.0, 600.0, 800.0, 1199.0, 1200.0]) {
    for (final panel in ReaderPanel.values) {
      testWidgets('$panel shares presentation and dismissal at width $width', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var bodyTaps = 0;
        var selected = false;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Theme(
              data: ThemeData.dark(),
              child: Builder(
                builder: (context) => Scaffold(
                  body: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => bodyTaps++,
                    child: Center(
                      child: FilledButton(
                        onPressed: () => showReaderPanel(
                          context,
                          panel: panel,
                          desktopKey: const Key('reader-test-desktop-panel'),
                          child: KeyedSubtree(
                            key: const Key('reader-test-panel'),
                            child: panel == ReaderPanel.contents
                                ? ReaderContentsPanel(
                                    itemCount: 1,
                                    itemBuilder: (context, index) => ListTile(
                                      title: const Text('Chapter one'),
                                      onTap: () {
                                        selected = true;
                                        Navigator.of(context).pop();
                                      },
                                    ),
                                  )
                                : Builder(
                                    builder: (context) => Material(
                                      child: SizedBox(
                                        height: 300,
                                        child: IconButton(
                                          tooltip: 'Close settings',
                                          onPressed: () =>
                                              Navigator.of(context).pop(),
                                          icon: const Icon(Icons.close),
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        child: const Text('Open panel'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        Future<void> open() async {
          await tester.tap(find.text('Open panel'));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('reader-test-panel')), findsOneWidget);
        }

        await open();
        expect(
          Theme.of(tester.element(find.byKey(const Key('reader-test-panel'))))
              .brightness,
          Brightness.dark,
        );
        if (width >= 600) {
          expect(find.byType(BottomSheet), findsNothing);
          final rect = tester.getRect(
            find.byKey(const Key('reader-test-desktop-panel')),
          );
          expect(rect.width, width >= 1200 ? 420 : (width - 48).clamp(0, 640));
          expect(rect.top, 32);
          expect(rect.bottom, 812);
          expect(
            rect.left,
            width >= 1200
                ? (panel == ReaderPanel.contents ? 24 : width - 444)
                : (width - rect.width) / 2,
          );
        } else {
          expect(find.byType(BottomSheet), findsOneWidget);
          final rect = tester.getRect(
            find.byKey(const Key('reader-test-panel')),
          );
          expect(rect.width, width.clamp(0, 640));
          expect(rect.bottom, 844);
        }

        final barrier = tester.widget<ModalBarrier>(
          find.byWidgetPredicate(
            (widget) =>
                widget is ModalBarrier && widget.color == Colors.black45,
          ),
        );
        expect(barrier.dismissible, isTrue);
        expect(
          tester.getRect(find.byWidget(barrier)),
          Rect.fromLTWH(0, 0, width, 844),
        );

        await tester.tapAt(Offset(width / 2, 4));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reader-test-panel')), findsNothing);
        expect(bodyTaps, 0);
        await open();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reader-test-panel')), findsNothing);
        await open();
        if (panel == ReaderPanel.contents) {
          await tester.tap(find.text('Chapter one'));
          expect(selected, isTrue);
        } else {
          await tester.tap(find.byTooltip('Close settings'));
        }
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reader-test-panel')), findsNothing);
        if (width < 600) {
          await open();
          final rect = tester.getRect(
            find.byKey(const Key('reader-test-panel')),
          );
          await tester.dragFrom(
            Offset(width / 2, rect.top + 16),
            const Offset(0, 844),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('reader-test-panel')), findsNothing);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
