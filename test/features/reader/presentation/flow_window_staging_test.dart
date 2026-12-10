import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_selection_boundary.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Windows implements FlowChapterWindowReader {
  _Windows(FlowChapter chapter)
    : pieces = partitionFlowChapter(chapter, targetCharacters: 1200);
  final List<FlowChapterWindow> pieces;
  final reads = <int>[];
  bool boundedCache = false;
  final _cache = <int, FlowChapterWindow>{};

  @override
  FlowChapterWindowIndex chapterWindows(int chapter) => pieces.first.index;

  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    reads.add(window);
    if (!boundedCache) return pieces[window];
    final cached = _cache.remove(window);
    if (cached != null) {
      _cache[window] = cached;
      return cached;
    }
    // 模拟外部快照重读：缓存淘汰后正文相同，但块是新对象。
    final source = pieces[window];
    final content = source.content;
    final value = FlowChapterWindow(
      index: source.index,
      window: source.window,
      content: FlowChapter(
        index: content.index,
        title: content.title,
        sourceKey: content.sourceKey,
        text: content.text,
        blocks: [
          for (final block in content.blocks) FlowBlock.text(block.inlines),
        ],
      ),
    );
    _cache[window] = value;
    if (_cache.length > 3) _cache.remove(_cache.keys.first);
    return value;
  }
}

void main() {
  late FlowChapter chapter;
  late FlowTextIndex full;
  late _Windows reader;
  late FlowChapterWindowIndex windows;
  TextOffsetLocator? saved;
  FlowPagination? pagination;

  setUp(() {
    final blocks = [
      for (var i = 0; i < 100; i++)
        FlowBlock.text([
          FlowInline(text: 'Paragraph $i. ${'Reading text 中文. ' * 8}'),
        ]),
    ];
    chapter = FlowChapter(
      index: 0,
      sourceKey: 'staged:0',
      title: 'Staged chapter',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
    full = FlowTextIndex(chapter);
    reader = _Windows(chapter);
    windows = reader.chapterWindows(0);
    saved = null;
    pagination = null;
    expect(reader.pieces[3].content.blocks.length, greaterThan(4));
  });

  TextOffsetLocator at(int offset) => TextOffsetLocator(
    chapterIndex: 0,
    offset: 0,
    textRange: full.range(offset, offset),
  );

  Widget app({int center = 1, int request = 0}) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: FlowWindowChapterView(
        reader: reader,
        windows: windows,
        loadChapter: () async => chapter,
        initialPosition: at(windows.start(center)),
        positionRequest: request,
        preferences: const TextReadingPreferences(),
        onPositionChanged: (value) => saved = value,
        onChapterSelected: (_) {},
        onPaginationChanged: (value) => pagination = value,
      ),
    ),
  );

  FlowChapterRenderer body(WidgetTester tester) =>
      tester.widget(find.byType(FlowChapterRenderer));

  Future<void> startHandover(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    for (
      var turn = 0;
      turn < 30 && body(tester).windowTextIndex!.start < windows.start(1);
      turn++
    ) {
      pagination!.onNextPage();
      await tester.pump();
      await tester.pump();
    }
    expect(body(tester).windowTextIndex!.start, windows.start(1));
    expect(body(tester).windowTextIndex!.end, lessThan(windows.ends[3]));
  }

  Future<void> startReverseHandover(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app(center: 2));
    await tester.pumpAndSettle();
    final retained = body(tester).chapter.blocks
        .take(
          body(tester).chapter.blocks.length -
              reader.pieces[3].content.blocks.length,
        )
        .toList();
    for (
      var turn = 0;
      turn < 30 && body(tester).windowTextIndex!.end > windows.ends[2];
      turn++
    ) {
      pagination!.onPreviousPage();
      await tester.pump();
      await tester.pump();
    }
    expect(body(tester).windowTextIndex!.end, windows.ends[2]);
    expect(body(tester).windowTextIndex!.start, greaterThan(0));
    if (reader.boundedCache) {
      for (final block in retained) {
        expect(
          body(tester).chapter.blocks
              .any((current) => identical(block, current)),
          isTrue,
          reason: 'Overlapping window was evicted and decoded again',
        );
      }
    }
  }

  testWidgets(
    'reverse reads retain overlapping block identity in a three-window cache',
    (tester) async {
      reader.boundedCache = true;
      await startReverseHandover(tester);
      await tester.pumpAndSettle();
      expect(
        body(tester).windowTextIndex!.text,
        full.text.substring(0, windows.ends[2]),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reverse handover prepends bounded batches with canonical positions',
    (tester) async {
      await startReverseHandover(tester);
      var previousCount = body(tester).chapter.blocks.length;
      final anchor = saved!.textRange!;
      final complete = reader.pieces
          .take(3)
          .expand((piece) => piece.content.blocks)
          .toList();
      for (
        var frame = 0;
        frame < 16 && body(tester).windowTextIndex!.start > 0;
        frame++
      ) {
        await tester.pump();
        final current = body(tester);
        expect(
          current.chapter.blocks.length - previousCount,
          inInclusiveRange(0, 4),
        );
        expect(
          current.chapter.blocks.length,
          lessThanOrEqualTo(complete.length),
        );
        expect(current.windowTextIndex!.revision, full.revision);
        expect(current.windowTextIndex!.end, windows.ends[2]);
        expect(saved!.textRange!.start, anchor.start);
        previousCount = current.chapter.blocks.length;
      }
      await tester.pumpAndSettle();
      expect(body(tester).chapter.blocks, orderedEquals(complete));
      expect(
        body(tester).windowTextIndex!.text,
        full.text.substring(0, windows.ends[2]),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'touch pauses prepends and reverse preview consumes pending prefix',
    (tester) async {
      await startReverseHandover(tester);
      final gesture = await tester.startGesture(const Offset(195, 350));
      final current = body(tester);
      final count = current.chapter.blocks.length;
      final start = current.windowTextIndex!.start;
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump();
      }
      expect(body(tester).chapter.blocks.length, count);
      final preview = await current.prepareWindowBoundary!(-1);
      final renderer = preview!(() {}) as FlowChapterRenderer;
      expect(renderer.windowTextIndex!.start, 0);
      expect(renderer.windowTextIndex!.end, start);
      expect(renderer.windowTextIndex!.text, full.text.substring(0, start));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(body(tester).windowTextIndex!.start, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reverse selection consumes pending prefix without skipping to another window',
    (tester) async {
      await startReverseHandover(tester);
      final current = body(tester);
      final start = current.windowTextIndex!.start;
      final request = FlowSelectionBoundaryRequest(
        direction: -1,
        range: full.range(start, start + 4),
      );
      expect(await current.onSelectionBoundary!(request), isTrue);
      await tester.pumpAndSettle();
      expect(body(tester).windowTextIndex!.start, 0);
      expect(body(tester).windowTextIndex!.end, windows.ends[2]);
      expect(reader.reads, isNot(contains(4)));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reverse partial boundary restores preceding canonical character',
    (tester) async {
      await startReverseHandover(tester);
      final current = body(tester);
      final preceding = current.windowTextIndex!.start - 1;
      current.onPreviousChapter!();
      await tester.pumpAndSettle();
      expect(saved!.textRange!.start, preceding);
      expect(
        body(tester).windowTextIndex!.validate(saved!.textRange!),
        TextRangeStatus.resolved,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('explicit navigation cancels queued prepends', (tester) async {
    await startReverseHandover(tester);
    await tester.pumpWidget(app(center: 5, request: 1));
    await tester.pumpAndSettle();
    expect(body(tester).windowTextIndex!.start, windows.start(4));
    expect(body(tester).windowTextIndex!.end, windows.ends[6]);
    expect(saved!.textRange!.start, greaterThanOrEqualTo(windows.start(5)));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'forward handover appends bounded batches with canonical positions',
    (tester) async {
      await startHandover(tester);
      var previousCount = body(tester).chapter.blocks.length;
      final anchor = saved!.textRange!;
      final complete = reader.pieces
          .skip(1)
          .take(3)
          .expand((piece) => piece.content.blocks)
          .toList();
      for (
        var frame = 0;
        frame < 16 && body(tester).windowTextIndex!.end < windows.ends[3];
        frame++
      ) {
        await tester.pump();
        final current = body(tester);
        expect(
          current.chapter.blocks.length - previousCount,
          inInclusiveRange(0, 4),
        );
        expect(
          current.chapter.blocks.length,
          lessThanOrEqualTo(complete.length),
        );
        expect(current.windowTextIndex!.revision, full.revision);
        expect(saved!.textRange!.start, anchor.start);
        previousCount = current.chapter.blocks.length;
      }
      await tester.pumpAndSettle();
      expect(body(tester).chapter.blocks, orderedEquals(complete));
      expect(
        body(tester).windowTextIndex!.text,
        full.text.substring(windows.start(1), windows.ends[3]),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('touch pauses staged appends and cancellation resumes them', (
    tester,
  ) async {
    await startHandover(tester);
    final gesture = await tester.startGesture(const Offset(195, 350));
    final count = body(tester).chapter.blocks.length;
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump();
      expect(body(tester).chapter.blocks.length, count);
    }
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(body(tester).windowTextIndex!.end, windows.ends[3]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'pending tail is used for page preview without skipping a window',
    (tester) async {
      await startHandover(tester);
      final current = body(tester);
      final preview = await current.prepareWindowBoundary!(1);
      final next = preview!(() {}) as FlowChapterRenderer;
      expect(next.windowTextIndex!.start, current.windowTextIndex!.end);
      expect(next.windowTextIndex!.end, windows.ends[3]);
      expect(
        next.windowTextIndex!.text,
        full.text.substring(current.windowTextIndex!.end, windows.ends[3]),
      );
      expect(reader.reads, isNot(contains(4)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('selection consumes pending tail before reading another window', (
    tester,
  ) async {
    await startHandover(tester);
    final current = body(tester);
    final end = current.windowTextIndex!.end;
    final request = FlowSelectionBoundaryRequest(
      direction: 1,
      range: full.range(end - 4, end),
    );
    expect(await current.onSelectionBoundary!(request), isTrue);
    await tester.pumpAndSettle();
    expect(body(tester).windowTextIndex!.end, windows.ends[3]);
    expect(reader.reads, isNot(contains(4)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('explicit navigation cancels queued appends from the old band', (
    tester,
  ) async {
    await startHandover(tester);
    await tester.pumpWidget(app(center: 5, request: 1));
    await tester.pumpAndSettle();
    expect(body(tester).windowTextIndex!.start, windows.start(4));
    expect(body(tester).windowTextIndex!.end, windows.ends[6]);
    expect(saved!.textRange!.start, greaterThanOrEqualTo(windows.start(5)));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'turning at a partial boundary restores the next canonical text',
    (tester) async {
      await startHandover(tester);
      final current = body(tester);
      final nextCharacter = current.windowTextIndex!.end;
      current.onNextChapter!();
      await tester.pumpAndSettle();
      expect(saved!.textRange!.start, nextCharacter);
      expect(
        body(tester).windowTextIndex!.validate(saved!.textRange!),
        TextRangeStatus.resolved,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cancelled selection cannot force publication of a pending tail',
    (tester) async {
      await startHandover(tester);
      final current = body(tester);
      final end = current.windowTextIndex!.end;
      final request = FlowSelectionBoundaryRequest(
        direction: 1,
        range: full.range(end - 4, end),
      )..cancel();
      expect(await current.onSelectionBoundary!(request), isFalse);
      final preview = await current.prepareWindowBoundary!(1);
      expect(
        (preview!(() {}) as FlowChapterRenderer).windowTextIndex!.start,
        end,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
