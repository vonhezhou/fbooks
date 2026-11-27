import 'dart:async';

import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_selection_boundary.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class _Reader implements FlowChapterWindowReader {
  _Reader() {
    final blocks = [
      for (var i = 0; i < 16; i++)
        FlowBlock.text([
          FlowInline(
            text: 'Paragraph $i. ${'Reading words stay precise. ' * 6}',
          ),
        ]),
    ];
    chapter = FlowChapter(
      index: 0,
      title: 'Selection boundary',
      sourceKey: 'boundary:chapter',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
    pieces = partitionFlowChapter(chapter, targetCharacters: 200);
  }
  late final FlowChapter chapter;
  late final List<FlowChapterWindow> pieces;
  final reads = <int>[];
  Future<FlowChapterWindow> Function(int)? onRead;
  @override
  FlowChapterWindowIndex chapterWindows(int chapter) => pieces.first.index;
  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    reads.add(window);
    return onRead == null ? pieces[window] : await onRead!(window);
  }
}

class _Harness {
  final reader = _Reader();
  int wholeReads = 0;
  TextOffsetLocator? position;
  late final full = FlowTextIndex(reader.chapter);
  late final windows = reader.chapterWindows(0);
  FlowSelectionBoundaryRequest request(int direction) =>
      FlowSelectionBoundaryRequest(
        direction: direction,
        range: full.range(windows.start(5) + 10, windows.start(5) + 20),
      );
  Widget app({
    int window = 5,
    int revision = 0,
    bool preview = false,
  }) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: FlowWindowChapterView(
        reader: reader,
        windows: windows,
        loadChapter: () async {
          wholeReads++;
          return reader.chapter;
        },
        initialPosition: TextOffsetLocator(
          chapterIndex: 0,
          chapterId: full.chapterKey,
          offset: 0,
          textRange: full.range(windows.start(window), windows.start(window)),
        ),
        positionRequest: revision,
        previewOnly: preview,
        preferences: const TextReadingPreferences(mode: TextReadingMode.scroll),
        onPositionChanged: (value) => position = value,
        onChapterSelected: (_) {},
        onPaginationChanged: (_) {},
      ),
    ),
  );
  FlowChapterRenderer renderer(WidgetTester tester) =>
      tester.widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer));
  Future<bool> expand(
    WidgetTester tester,
    FlowSelectionBoundaryRequest request,
  ) => renderer(tester).onSelectionBoundary!(request);
  String? selected(WidgetTester tester) => tester
      .widgetList<SelectionContainer>(find.byType(SelectionContainer))
      .firstWhere((w) => w.child is Listener)
      .delegate!
      .getSelectedContent()
      ?.plainText;
  Future<void> select(WidgetTester tester) async {
    final paragraph = tester
        .renderObjectList<RenderParagraph>(find.byType(RichText))
        .firstWhere((p) => p.text.toPlainText().startsWith('Paragraph 5.'));
    final box = paragraph
        .getBoxesForSelection(
          const TextSelection(baseOffset: 14, extentOffset: 16),
        )
        .first;
    await tester.longPressAt(paragraph.localToGlobal(box.toRect().center));
    await tester.pumpAndSettle();
  }
}

void main() {
  for (final direction in [-1, 1]) {
    testWidgets(
      'selection preparation adds only the adjacent window $direction',
      (tester) async {
        final h = _Harness();
        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();
        await h.select(tester);
        final before = h.renderer(tester).windowTextIndex!;
        final previousPosition = h.position!.textRange!;
        final previousReads = h.reader.reads.length;
        expect(await h.expand(tester, h.request(direction)), isTrue);
        await tester.pumpAndSettle();
        final after = h.renderer(tester).windowTextIndex!;
        final next = direction < 0 ? 3 : 7;
        expect(h.reader.reads.sublist(previousReads), [next]);
        expect(after.start, direction < 0 ? h.windows.start(3) : before.start);
        expect(after.end, direction > 0 ? h.windows.ends[7] : before.end);
        expect(after.text, h.full.text.substring(after.start, after.end));
        expect(after.revision, before.revision);
        expect(h.position!.textRange!.chapterKey, previousPosition.chapterKey);
        expect(h.position!.textRange!.revision, previousPosition.revision);
        expect(h.wholeReads, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'cancelled and concurrent boundary reads leave the active band intact',
    (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      await h.select(tester);
      final before = h.renderer(tester).chapter;
      final pending = Completer<FlowChapterWindow>();
      h.reader.onRead = (_) => pending.future;
      final request = h.request(1);
      final operation = h.expand(tester, request);
      expect(await h.expand(tester, h.request(1)), isFalse);
      request.cancel();
      pending.complete(h.reader.pieces[7]);
      expect(await operation, isFalse);
      await tester.pumpAndSettle();
      expect(h.renderer(tester).chapter, same(before));
      expect(h.reader.reads.where((w) => w == 7), hasLength(1));
      expect(h.wholeReads, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'failed boundary read retains selection and retries the same target',
    (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      await h.select(tester);
      final before = h.renderer(tester).chapter;
      final selected = h.selected(tester);
      expect(selected, isNotEmpty);
      h.reader.onRead = (_) async => throw StateError('Window read failed');
      expect(await h.expand(tester, h.request(1)), isFalse);
      await tester.pumpAndSettle();
      expect(h.renderer(tester).chapter, same(before));
      expect(find.textContaining('Window read failed'), findsOneWidget);
      expect(h.selected(tester), selected);
      h.reader.onRead = null;
      expect(await h.expand(tester, h.request(1)), isTrue);
      await tester.pumpAndSettle();
      expect(h.renderer(tester).windowTextIndex!.end, h.windows.ends[7]);
      expect(h.reader.reads.where((w) => w == 7), hasLength(2));
      expect(h.wholeReads, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ending selection releases the expanded band back to three windows',
    (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      await h.select(tester);
      expect(await h.expand(tester, h.request(1)), isTrue);
      await tester.pumpAndSettle();
      expect(await h.expand(tester, h.request(1)), isTrue);
      await tester.pumpAndSettle();
      expect(h.renderer(tester).windowTextIndex!.end, h.windows.ends[8]);
      tester
          .state<SelectionAreaState>(find.byType(SelectionArea))
          .selectableRegion
          .clearSelection();
      await tester.pumpAndSettle();
      expect(h.renderer(tester).windowTextIndex!.start, h.windows.start(4));
      expect(h.renderer(tester).windowTextIndex!.end, h.windows.ends[6]);
      expect(h.wholeReads, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'stale selection identity and mismatched window cannot replace the active snapshot',
    (tester) async {
      final h = _Harness();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      await h.select(tester);
      final before = h.renderer(tester).chapter;
      final count = h.reader.reads.length;
      final valid = h.request(1);
      final stale = FlowSelectionBoundaryRequest(
        direction: 1,
        range: TextRange(
          chapterKey: valid.range.chapterKey,
          revision: 'changed-revision',
          start: valid.range.start,
          end: valid.range.end,
        ),
      );
      expect(await h.expand(tester, stale), isFalse);
      expect(h.reader.reads, hasLength(count));
      h.reader.onRead = (_) async => h.reader.pieces[8];
      expect(await h.expand(tester, valid), isFalse);
      await tester.pumpAndSettle();
      expect(h.renderer(tester).chapter, same(before));
      expect(h.selected(tester), isNotEmpty);
      expect(
        find.textContaining('does not match chapter snapshot'),
        findsOneWidget,
      );
      h.reader.onRead = null;
      expect(await h.expand(tester, h.request(1)), isTrue);
      await tester.pumpAndSettle();
      expect(h.renderer(tester).windowTextIndex!.end, h.windows.ends[7]);
      expect(tester.takeException(), isNull);
    },
  );

  for (final dispose in [false, true]) {
    testWidgets(
      'navigation or disposal rejects a late boundary result dispose=$dispose',
      (tester) async {
        final h = _Harness();
        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();
        await h.select(tester);
        final pending = Completer<FlowChapterWindow>();
        h.reader.onRead = (w) async =>
            w == 7 ? await pending.future : h.reader.pieces[w];
        final operation = h.expand(tester, h.request(1));
        await tester.pumpWidget(
          dispose ? const SizedBox() : h.app(window: 12, revision: 1),
        );
        await tester.pumpAndSettle();
        pending.complete(h.reader.pieces[7]);
        expect(await operation, isFalse);
        await tester.pumpAndSettle();
        if (!dispose) {
          expect(
            h.renderer(tester).windowTextIndex!.start,
            h.windows.start(11),
          );
          expect(h.renderer(tester).windowTextIndex!.end, h.windows.ends[13]);
        }
        expect(h.wholeReads, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
