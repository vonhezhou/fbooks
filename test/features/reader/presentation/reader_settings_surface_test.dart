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

  for (final width in [390.0, 800.0, 1199.0, 1200.0]) {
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
        if (width >= 1200) {
          expect(find.byType(BottomSheet), findsNothing);
          final rect = tester.getRect(
            find.byKey(const Key('reader-test-desktop-panel')),
          );
          expect(rect.width, 420);
          expect(rect.top, 20);
          expect(rect.bottom, 824);
          expect(rect.left, panel == ReaderPanel.contents ? 20 : width - 440);
        } else {
          expect(find.byType(BottomSheet), findsOneWidget);
          final rect = tester.getRect(
            find.byKey(const Key('reader-test-panel')),
          );
          expect(rect.width, width.clamp(0, 640));
          expect(rect.bottom, 844);
        }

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
        if (width < 1200) {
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
