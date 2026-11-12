import 'dart:async';

import 'package:fbooks/features/reader/presentation/reader_contents_panel.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('selects the entry covering the current position between outline destinations', () {
    expect(readerContentsIndexForPosition([1, 10, 20], 15), 1);
    expect(readerContentsIndexForPosition([1, 10, 20], 20), 2);
    expect(readerContentsIndexForPosition([1, 10, 20], 99), 2);
    expect(readerContentsIndexForPosition([10, 20], 5), isNull);
    expect(readerContentsIndexForPosition([], 5), isNull);
    expect(readerContentsIndexForPosition([null, 1, null, 10], 5), 1);
    expect(readerContentsIndexForPosition([1, 10, 10, 20], 15), 1);
    expect(readerContentsIndexForPosition([20, 1, 10], 15), 2);
  });

  for (final width in [390.0, 800.0, 1200.0]) {
    testWidgets(
      'opens a long outline at its current variable-height item at $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final built = <int>{};
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    child: const Text('Open'),
                    onPressed: () => showReaderPanel(
                      context,
                      panel: ReaderPanel.contents,
                      desktopKey: const Key('test-contents-panel'),
                      child: ReaderContentsPanel(
                        itemCount: 500,
                        selectedIndex: 399,
                        currentPosition: 'Page 400 of 500',
                        itemBuilder: (context, index) {
                          built.add(index);
                          return ListTile(
                            key: ValueKey(index),
                            selected: index == 399,
                            title: Text(
                              'Chapter $index ${List.filled(index % 3, 'A long title that wraps').join(' ')}',
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text('Current position · Page 400 of 500'), findsOneWidget);
        final current = find.byKey(const ValueKey(399));
        expect(current.hitTestable(), findsOneWidget);
        expect(tester.widget<ListTile>(current).selected, isTrue);
        expect(
          tester.getTopLeft(find.byKey(const ValueKey(398))).dy,
          lessThan(tester.getTopLeft(current).dy),
        );
        expect(
          tester.getTopLeft(find.byKey(const ValueKey(400))).dy,
          greaterThan(tester.getTopLeft(current).dy),
        );
        expect(built.length, lessThan(60));
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Close table of contents'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(current.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'positions the current item after loading and supports an empty outline',
    (tester) async {
      final loaded = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FutureBuilder<void>(
              future: loaded.future,
              builder: (context, snapshot) => ReaderContentsPanel(
                itemCount: 200,
                selectedIndex: 180,
                loading: snapshot.connectionState != ConnectionState.done,
                itemBuilder: (context, index) =>
                    ListTile(key: ValueKey(index), title: Text('$index')),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      loaded.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey(180)).hitTestable(), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ReaderContentsPanel(
              itemCount: 0,
              itemBuilder: (_, _) => const SizedBox(),
            ),
          ),
        ),
      );
      expect(find.byType(ListTile), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
