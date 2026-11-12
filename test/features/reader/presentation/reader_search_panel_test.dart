import 'dart:async';

import 'package:fbooks/application/reader/book_text_search.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/features/reader/presentation/reader_search_panel.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    're-search discards an older in-flight section and failure can retry',
    () async {
      final source = _ControlledSource();
      final controller = ReaderSearchController(
        source: source,
        search: const BookTextSearch(),
      );
      addTearDown(controller.dispose);
      controller.submit('old');
      await Future<void>.delayed(Duration.zero);
      final old = source.pending;
      controller.submit('new');
      await Future<void>.delayed(Duration.zero);
      final latest = source.pending;
      old.complete(const BookSearchSection(index: 0, text: 'old'));
      final finished = Completer<void>();
      controller.addListener(() {
        if (!controller.searching && !finished.isCompleted) finished.complete();
      });
      latest.completeError(StateError('failed read'));
      await finished.future;
      expect(controller.failed, isTrue);
      expect(controller.hits, isEmpty);
      final retried = Completer<void>();
      controller.addListener(() {
        if (!controller.searching && !retried.isCompleted) retried.complete();
      });
      controller.submit('new');
      await Future<void>.delayed(Duration.zero);
      source.pending.complete(const BookSearchSection(index: 0, text: 'new'));
      await retried.future;
      expect(controller.failed, isFalse);
      expect(controller.hits.single.snippet, 'new');
    },
  );

  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'search panel submits, navigates, clears and cancels at width $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = ReaderSearchController(
          source: _TextSource(),
          search: const BookTextSearch(),
        );
        addTearDown(controller.dispose);
        final selected = <BookSearchHit>[];
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ReaderSearchPanel(
                controller: controller,
                onSelected: selected.add,
              ),
            ),
          ),
        );
        await tester.enterText(
          find.byKey(const Key('reader-search-query')),
          'needle',
        );
        await tester.runAsync(() async {
          await tester.testTextInput.receiveAction(TextInputAction.search);
          while (controller.searching) {
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
        });
        await tester.pumpAndSettle();
        expect(find.byType(ListTile), findsNWidgets(2));
        await tester.tap(find.byKey(const Key('reader-search-next')));
        await tester.pump();
        expect(selected.single.start, 0);
        await tester.tap(find.byKey(const Key('reader-search-next')));
        await tester.pump();
        expect(selected.last.start, greaterThan(0));
        await tester.tap(find.byKey(const Key('reader-search-previous')));
        await tester.pump();
        expect(selected.last.start, 0);
        await tester.enterText(
          find.byKey(const Key('reader-search-query')),
          'missing',
        );
        await tester.runAsync(() async {
          await tester.testTextInput.receiveAction(TextInputAction.search);
          while (controller.searching) {
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
        });
        await tester.pumpAndSettle();
        expect(find.text('No matches found'), findsOneWidget);
        expect(controller.hits, isEmpty);
        await tester.enterText(
          find.byKey(const Key('reader-search-query')),
          '',
        );
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();
        expect(find.text('No matches found'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('closing cancels loading and keeps already found results', () async {
    final source = _ControlledSource();
    final controller = ReaderSearchController(
      source: source,
      search: const BookTextSearch(),
    );
    controller.submit('needle');
    await Future<void>.delayed(Duration.zero);
    controller.cancel();
    source.pending.complete(const BookSearchSection(index: 0, text: 'needle'));
    await Future<void>.delayed(Duration.zero);
    expect(controller.cancelled, isTrue);
    expect(controller.hits, isEmpty);
    controller.dispose();
    controller.cancel();
  });
}

class _ControlledSource implements BookSearchSource {
  Completer<BookSearchSection> pending = Completer();
  @override
  int get sectionCount => 1;
  @override
  Future<BookSearchSection> loadSection(int index) {
    pending = Completer();
    return pending.future;
  }
}

class _TextSource implements BookSearchSource {
  @override
  int get sectionCount => 1;
  @override
  Future<BookSearchSection> loadSection(int index) async =>
      const BookSearchSection(
        index: 0,
        text: 'needle then needle',
        chapter: FlowChapter(
          index: 0,
          title: 'First',
          text: 'needle then needle',
        ),
      );
}
