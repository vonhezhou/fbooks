import '../../../support/source_visual_capture.dart';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/cupertino.dart'
    show
        cupertinoTextSelectionHandleControls,
        CupertinoTextSelectionToolbarButton;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

StaticSelectionContainerDelegate _selection(WidgetTester tester) =>
    tester
            .widgetList<SelectionContainer>(find.byType(SelectionContainer))
            .firstWhere((w) => w.child is Listener)
            .delegate!
        as StaticSelectionContainerDelegate;

Offset _handle(WidgetTester tester, {required bool start}) {
  final delegate = _selection(tester);
  final point = (start
      ? delegate.value.startSelectionPoint
      : delegate.value.endSelectionPoint)!;
  final platform = Theme.of(
    tester.element(find.byType(FlowTextSelection).first),
  ).platform;
  final controls = platform == TargetPlatform.iOS
      ? cupertinoTextSelectionHandleControls
      : materialTextSelectionHandleControls;
  return MatrixUtils.transformPoint(
        delegate.getTransformTo(null),
        point.localPosition,
      ) -
      controls.getHandleAnchor(point.handleType, point.lineHeight) +
      controls.getHandleSize(point.lineHeight).center(Offset.zero);
}

Future<void> _highlight(WidgetTester tester) async {
  if (find.text('Highlight').evaluate().isEmpty) {
    if (find.byIcon(Icons.more_vert).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(Icons.more_vert));
    } else {
      final chevron = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter.runtimeType.toString() == '_RightCupertinoChevronPainter',
      );
      await tester.tap(
        find
            .ancestor(
              of: chevron,
              matching: find.byType(CupertinoTextSelectionToolbarButton),
            )
            .first,
      );
    }
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('Highlight'));
  await tester.pumpAndSettle();
}

class _Windows implements FlowChapterWindowReader {
  _Windows(FlowChapter chapter)
    : pieces = partitionFlowChapter(chapter, targetCharacters: 700);
  final List<FlowChapterWindow> pieces;
  final reads = <int>[];
  @override
  FlowChapterWindowIndex? chapterWindows(int chapter) => pieces.first.index;
  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    reads.add(window);
    return pieces[window];
  }
}

class _Reader {
  _Reader({
    this.rtl = false,
    this.mode = TextReadingMode.paged,
    this.doublePage = false,
    this.legacy = false,
    this.windowed = false,
  });
  final bool rtl;
  final TextReadingMode mode;
  final bool doublePage;
  final bool legacy;
  final bool windowed;
  int revision = 0;
  TextOffsetLocator position = const TextOffsetLocator(
    chapterIndex: 0,
    offset: 0,
  );
  late final lines = List.generate(
    80,
    (i) => rtl
        ? 'سطر $i. مرحبا بكم في القراءة العربية الجميلة اليوم.'
        : 'Line $i. Reading words stay at their exact source positions.',
  );
  late final blocks = [
    for (final line in lines) FlowBlock.text([FlowInline(text: line)]),
  ];
  late final text = windowed ? flowBlocksText(blocks) : lines.join('\n');
  late final chapter = FlowChapter(
    index: 0,
    title: 'Paging',
    sourceKey: 'paging',
    text: text,
    blocks: windowed ? blocks : const [],
    transitionalHtml: legacy
        ? '<html><body><div style="margin:0 36px">${lines.map((line) => '<p dir="${rtl ? 'rtl' : 'ltr'}">$line</p>').join()}</div></body></html>'
        : null,
  );
  late final index = FlowTextIndex(chapter);
  late final windows = _Windows(chapter);
  int fullReads = 0;
  String? annotationQuote;
  TextReadingPreferences get preferences => TextReadingPreferences(
    mode: mode,
    doublePage: doublePage,
    direction: rtl
        ? FlowReadingDirection.rightToLeft
        : FlowReadingDirection.leftToRight,
    fontSize: 18,
    lineHeight: 1.5,
    horizontalPadding: 24,
    topPadding: 24,
    bottomPadding: 24,
  );
  void annotate(TextOffsetLocator locator, String quote) {
    annotation = locator.textRange;
    annotationQuote = quote;
  }

  Widget get body {
    if (windowed) {
      return FlowWindowChapterView(
        reader: windows,
        windows: windows.chapterWindows(0)!,
        loadChapter: () async {
          fullReads++;
          return chapter;
        },
        initialPosition: position,
        preferences: preferences,
        onPositionChanged: (_) {},
        onChapterSelected: (_) {},
        onPaginationChanged: (value) => pages = value,
        onAnnotate: (locator, quote, _) async => annotate(locator, quote),
      );
    }
    return FlowChapterRenderer(
      chapter: chapter,
      initialPosition: position,
      showChapterTitle: false,
      preferences: preferences,
      onPositionChanged: (_) {},
      onChapterSelected: (_) {},
      onPaginationChanged: (value) => pages = value,
      onAnnotate: (locator, quote, _) async => annotate(locator, quote),
    );
  }

  FlowPagination? pages;
  TextRange? annotation;
  int chapterTurns = 0;

  Widget app() => MaterialApp(
    theme: sourcePreviewTheme(ThemeData()),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: legacy || windowed
          ? body
          : FlowContentViewport(
              position: position,
              mode: mode,
              doublePage: doublePage,
              rightToLeft: rtl,
              pagePadding: const EdgeInsets.all(24),
              textIndex: index,
              contentRevision: (text, revision),
              onPositionChanged: (_) {},
              onPaginationChanged: (value) => pages = value,
              onAnnotate: (range, _) => annotation = range,
              onPreviousChapter: () => chapterTurns++,
              onNextChapter: () => chapterTurns++,
              controlsBuilder: (_, _) => const SizedBox.shrink(),
              child: Text(
                text,
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                style: const TextStyle(fontSize: 18, height: 1.5),
              ),
            ),
    ),
  );

  Future<void> mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(pages!.pageCount, greaterThan(3));
  }

  Rect viewport(WidgetTester tester) {
    final bounds = tester.getRect(find.byType(FlowContentViewport));
    return doublePage
        ? Rect.fromLTWH(
            bounds.left,
            bounds.top,
            bounds.width / 2,
            bounds.height,
          )
        : bounds;
  }

  Offset wordPoint(WidgetTester tester) {
    final word = rtl ? 'القراءة' : 'Reading';
    final bounds = viewport(tester);
    Offset? best;
    var distance = double.infinity;
    for (final paragraph in tester.renderObjectList<RenderParagraph>(
      find.byType(RichText),
    )) {
      final value = paragraph.text.toPlainText();
      for (final match in RegExp(word).allMatches(value)) {
        for (final box in paragraph.getBoxesForSelection(
          TextSelection(baseOffset: match.start, extentOffset: match.end),
        )) {
          final point = paragraph.localToGlobal(box.toRect().center);
          final delta = (point - bounds.center).distanceSquared;
          if (bounds.deflate(24).contains(point) && delta < distance) {
            distance = delta;
            best = point;
          }
        }
      }
    }
    expect(best, isNotNull);
    return best!;
  }

  Future<void> select(WidgetTester tester, {int? page}) async {
    if (page != null) {
      pages!.onPageSelected(page);
      await tester.pumpAndSettle();
    }
    await tester.longPressAt(wordPoint(tester));
    await tester.pumpAndSettle();
    expect(
      _selection(tester).getSelectedContent()!.plainText,
      rtl ? 'القراءة' : 'Reading',
    );
  }

  Future<TestGesture> drag(
    WidgetTester tester, {
    bool start = false,
    int direction = 1,
  }) async {
    final bounds = viewport(tester);
    final gesture = await tester.startGesture(_handle(tester, start: start));
    await gesture.moveTo(
      Offset(
        (direction > 0) != rtl ? bounds.right - 5 : bounds.left + 5,
        bounds.center.dy,
      ),
    );
    await tester.pump();
    await gesture.moveBy(const Offset(0, 1));
    await tester.pump();
    return gesture;
  }
}

void main() {
  setUpAll(loadSourcePreviewFonts);
  final platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });
  for (final rtl in [false, true]) {
    testWidgets(
      'edge dwell extends the end over loaded pages and release stops rtl=$rtl',
      (tester) async {
        final reader = _Reader(rtl: rtl);
        await reader.mount(tester);
        await reader.select(tester);
        final fixedStart = _selection(tester).getSelection()!.startOffset;
        final gesture = await reader.drag(tester);
        await tester.pump(const Duration(milliseconds: 499));
        expect(reader.pages!.pageIndex, 0);
        final before = _selection(tester).getSelection()!;
        await tester.pump(const Duration(milliseconds: 1));
        await tester.pumpAndSettle();
        expect(reader.pages!.pageIndex, 1);
        final after = _selection(tester).getSelection()!;
        expect(after.startOffset, fixedStart);
        expect(after.endOffset, greaterThan(before.endOffset));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(reader.pages!.pageIndex, 2);
        expect(_selection(tester).getSelection()!.startOffset, fixedStart);
        await gesture.up();
        await tester.pumpAndSettle();
        final stopped = reader.pages!.pageIndex;
        await tester.pump(const Duration(seconds: 2));
        expect(reader.pages!.pageIndex, stopped);
        expect(reader.chapterTurns, 0);
        final selected = FlowTextIndex.normalize(
          _selection(tester).getSelectedContent()!.plainText,
        );
        await _highlight(tester);
        expect(
          reader.index.validate(reader.annotation!),
          TextRangeStatus.resolved,
        );
        expect(
          reader.index.text.substring(
            reader.annotation!.start,
            reader.annotation!.end,
          ),
          selected,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );

    testWidgets(
      'start handle goes backwards and stops at the loaded beginning rtl=$rtl',
      (tester) async {
        final reader = _Reader(rtl: rtl);
        await reader.mount(tester);
        await reader.select(tester, page: 2);
        final before = _selection(tester).getSelection()!;
        final gesture = await reader.drag(tester, start: true, direction: -1);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(reader.pages!.pageIndex, 1);
        expect(_selection(tester).getSelection()!.endOffset, before.endOffset);
        expect(
          _selection(tester).getSelection()!.startOffset,
          lessThan(before.startOffset),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(reader.pages!.pageIndex, 0);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(reader.pages!.pageIndex, 0);
        expect(reader.chapterTurns, 0);
        expect(_selection(tester).getSelection()!.endOffset, before.endOffset);
        await gesture.up();
        await tester.pumpAndSettle();
        final selected = FlowTextIndex.normalize(
          _selection(tester).getSelectedContent()!.plainText,
        );
        await _highlight(tester);
        expect(
          reader.index.text.substring(
            reader.annotation!.start,
            reader.annotation!.end,
          ),
          selected,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );

    testWidgets(
      'last loaded page never navigates to another chapter rtl=$rtl',
      (tester) async {
        final reader = _Reader(rtl: rtl);
        await reader.mount(tester);
        final last = reader.pages!.pageCount - 1;
        await reader.select(tester, page: last);
        final gesture = await reader.drag(tester);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(reader.pages!.pageIndex, last);
        expect(reader.chapterTurns, 0);
        await gesture.up();
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );
  }

  for (final rtl in [false, true]) {
    for (final legacy in [false, true]) {
      for (final start in [false, true]) {
        testWidgets(
          'real renderer preserves global quote and loaded band rtl=$rtl legacy=$legacy start=$start',
          (tester) async {
            final reader = _Reader(rtl: rtl, legacy: legacy, windowed: !legacy);
            await reader.mount(tester);
            await reader.select(tester, page: start ? 2 : null);
            final reads = legacy ? <int>[] : List<int>.of(reader.windows.reads);
            final page = reader.pages!.pageIndex;
            if (start) expect(page, greaterThan(0));
            final initial = _selection(tester).getSelection()!;
            final gesture = await reader.drag(
              tester,
              start: start,
              direction: start ? -1 : 1,
            );
            await tester.pump(const Duration(milliseconds: 500));
            await tester.pumpAndSettle();
            expect(reader.pages!.pageIndex, page + (start ? -1 : 1));
            final after = _selection(tester).getSelection()!;
            expect(
              start ? after.endOffset : after.startOffset,
              start ? initial.endOffset : initial.startOffset,
            );
            if (start) {
              expect(after.startOffset, lessThan(initial.startOffset));
            } else {
              expect(after.endOffset, greaterThan(initial.endOffset));
            }
            await gesture.moveBy(const Offset(0, 5));
            await tester.pump();
            final moved = _selection(tester).getSelection()!;
            expect(
              start ? moved.endOffset : moved.startOffset,
              start ? initial.endOffset : initial.startOffset,
            );
            if (!legacy) expect(reader.windows.reads, reads);
            expect(reader.fullReads, 0);
            await gesture.up();
            await tester.pumpAndSettle();
            final selected = FlowTextIndex.normalize(
              _selection(tester).getSelectedContent()!.plainText,
            );
            expect(selected.length, lessThan(reader.index.text.length ~/ 2));
            await _highlight(tester);
            expect(
              reader.index.validate(reader.annotation!),
              TextRangeStatus.resolved,
            );
            expect(FlowTextIndex.normalize(reader.annotationQuote!), selected);
            expect(
              reader.annotationQuote,
              reader.index.textFor(reader.annotation!),
            );
            expect(reader.fullReads, 0);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
          },
          variant: platforms,
        );
      }
    }
  }

  for (final stop in [
    'leave',
    'cancel',
    'up',
    'rebuild',
    'clear',
    'jump',
    'navigation',
    'page picker',
    'unmount',
    'second pointer',
  ]) {
    testWidgets('pending edge dwell stops on $stop', (tester) async {
      final reader = _Reader();
      await reader.mount(tester);
      await reader.select(tester);
      final gesture = await reader.drag(tester);
      await tester.pump(const Duration(milliseconds: 250));
      if (stop == 'leave') {
        await gesture.moveTo(reader.viewport(tester).center);
      } else if (stop == 'cancel') {
        await gesture.cancel();
      } else if (stop == 'up') {
        await gesture.up();
      } else if (stop == 'rebuild') {
        reader.revision++;
        await tester.pumpWidget(reader.app());
      } else if (stop == 'clear') {
        tester
            .state<SelectionAreaState>(find.byType(SelectionArea).first)
            .selectableRegion
            .clearSelection();
        await tester.pump();
        expect(_selection(tester).getSelection(), isNull);
      } else if (stop == 'jump') {
        final target = reader.index.end ~/ 2;
        reader.position = TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          textRange: reader.index.range(target, target),
        );
        await tester.pumpWidget(reader.app());
        await tester.pumpAndSettle();
      } else if (stop == 'navigation' || stop == 'page picker') {
        if (stop == 'navigation') {
          reader.pages!.onNextPage();
        } else {
          reader.pages!.onPageSelected(2);
        }
        await tester.pumpAndSettle();
      } else if (stop == 'unmount') {
        await tester.pumpWidget(const SizedBox());
      } else {
        final second = await tester.startGesture(
          const Offset(30, 30),
          pointer: 9,
        );
        await second.up();
      }
      final stoppedPage = reader.pages!.pageIndex;
      if (['jump', 'navigation', 'page picker'].contains(stop)) {
        expect(stoppedPage, greaterThan(0));
      }
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(reader.pages!.pageIndex, stoppedPage);
      expect(reader.chapterTurns, 0);
      if (!['cancel', 'up'].contains(stop)) await gesture.up();
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    }, variant: platforms);
  }

  testWidgets('horizontal single-page mode supports handle dwell', (
    tester,
  ) async {
    final reader = _Reader(mode: TextReadingMode.horizontal);
    await reader.mount(tester);
    await reader.select(tester);
    final initial = _selection(tester).getSelection()!;
    final gesture = await reader.drag(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(reader.pages!.pageIndex, 1);
    expect(_selection(tester).getSelection()!.startOffset, initial.startOffset);
    expect(
      _selection(tester).getSelection()!.endOffset,
      greaterThan(initial.endOffset),
    );
    await gesture.up();
    await tester.pumpWidget(const SizedBox());
  }, variant: platforms);

  testWidgets('leaving and reentering the edge requires a new dwell', (
    tester,
  ) async {
    final reader = _Reader();
    await reader.mount(tester);
    await reader.select(tester);
    final gesture = await reader.drag(tester);
    await tester.pump(const Duration(milliseconds: 250));
    await gesture.moveTo(reader.viewport(tester).center);
    await tester.pump(const Duration(milliseconds: 300));
    expect(reader.pages!.pageIndex, 0);
    final bounds = reader.viewport(tester);
    await gesture.moveTo(Offset(bounds.right - 5, bounds.center.dy));
    await tester.pump(const Duration(milliseconds: 499));
    expect(reader.pages!.pageIndex, 0);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(reader.pages!.pageIndex, 1);
    await gesture.cancel();
    await tester.pump(const Duration(seconds: 1));
    expect(reader.pages!.pageIndex, 1);
    await tester.pumpWidget(const SizedBox());
  }, variant: platforms);

  testWidgets('long-press text dragging does not activate handle page turns', (
    tester,
  ) async {
    final reader = _Reader();
    await reader.mount(tester);
    final gesture = await tester.startGesture(reader.wordPoint(tester));
    await tester.pump(const Duration(milliseconds: 600));
    final bounds = reader.viewport(tester);
    await gesture.moveTo(Offset(bounds.right - 5, bounds.center.dy));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(reader.pages!.pageIndex, 0);
    expect(reader.chapterTurns, 0);
    await gesture.up();
    await tester.pumpWidget(const SizedBox());
  }, variant: platforms);

  for (final config in [
    (TextReadingMode.scroll, false),
    (TextReadingMode.paged, true),
  ]) {
    testWidgets('scroll and double-page modes do not auto-turn $config', (
      tester,
    ) async {
      final reader = _Reader(mode: config.$1, doublePage: config.$2);
      await reader.mount(tester);
      await reader.select(tester);
      final before = reader.pages!.pageIndex;
      final gesture = await reader.drag(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(reader.pages!.pageIndex, before);
      expect(reader.chapterTurns, 0);
      await gesture.up();
      await tester.pumpWidget(const SizedBox());
    }, variant: platforms);
  }

  for (final stop in ['up', 'cancel', 'unmount']) {
    testWidgets('page-layout handoff stops on $stop', (tester) async {
      final reader = _Reader();
      await reader.mount(tester);
      await reader.select(tester);
      final gesture = await reader.drag(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(reader.pages!.pageIndex, 1);
      if (stop == 'unmount') {
        await tester.pumpWidget(const SizedBox());
        await gesture.up();
      } else if (stop == 'cancel') {
        await gesture.cancel();
      } else {
        await gesture.up();
      }
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(reader.pages!.pageIndex, 1);
      expect(reader.chapterTurns, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }, variant: platforms);
  }
}
