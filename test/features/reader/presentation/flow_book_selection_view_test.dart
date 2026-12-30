import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/application/reader/flow_book_selection_band.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';

import 'dart:async';

import 'package:fbooks/features/reader/presentation/flow_selection_boundary.dart';

import '../../../support/source_visual_capture.dart';

import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/cupertino.dart'
    show
        cupertinoTextSelectionHandleControls,
        CupertinoTextSelectionToolbarButton;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class _Session implements FlowReadingSession, FlowChapterWindowReader {
  _Session({int chapterCount = 3}) {
    chapters = [
      for (var chapter = 0; chapter < chapterCount; chapter++)
        _chapter(chapter),
    ];
    windows = [
      for (final chapter in chapters)
        partitionFlowChapter(chapter, targetCharacters: 300),
    ];
  }
  FlowChapter _chapter(int chapter) {
    final blocks = [
      for (var line = 0; line < 12; line++)
        FlowBlock.text([
          FlowInline(
            text:
                'Chapter $chapter line $line. Reading keeps exact source positions. Reading words cross chapter boundaries safely.',
          ),
        ]),
    ];
    return FlowChapter(
      index: chapter,
      title: 'Chapter $chapter',
      sourceKey: 'source:$chapter',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
  }

  late final List<FlowChapter> chapters;
  late final List<List<FlowChapterWindow>> windows;
  final reads = <(int, int)>[];
  final fullReads = <int>[];
  Completer<FlowChapterWindow>? pending;
  bool failNext = false;
  bool failFull = false;
  @override
  FlowDocument get document =>
      FlowDocument(publicationId: 'book', chapters: chapters);
  @override
  FlowChapterWindowIndex chapterWindows(int chapter) =>
      windows[chapter].first.index;
  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    reads.add((chapter, window));
    if (failNext) {
      failNext = false;
      throw StateError('read failed');
    }
    final waiting = pending;
    if (waiting != null) {
      pending = null;
      return waiting.future;
    }
    return windows[chapter][window];
  }

  @override
  Future<FlowChapter> loadChapter(int index) async {
    fullReads.add(index);
    if (failFull) throw StateError('full read failed');
    return chapters[index];
  }

  @override
  Future<void> close() async {}
}

StaticSelectionContainerDelegate _selection(WidgetTester tester) =>
    tester
            .widgetList<SelectionContainer>(find.byType(SelectionContainer))
            .firstWhere((w) => w.child is Listener)
            .delegate!
        as StaticSelectionContainerDelegate;
TextRange? _range(WidgetTester tester) {
  final raw = _selection(tester).getSelection();
  return raw == null
      ? null
      : tester
            .widget<FlowTextSelection>(find.byType(FlowTextSelection))
            .resolveRange(
              raw.startOffset,
              raw.endOffset,
              _selection(tester).getSelectedContent()?.plainText ?? '',
            );
}

Offset _handle(WidgetTester tester, bool start) {
  final selection = _selection(tester);
  final point = (start
      ? selection.value.startSelectionPoint
      : selection.value.endSelectionPoint)!;
  final controls =
      Theme.of(tester.element(find.byType(FlowTextSelection))).platform ==
          TargetPlatform.iOS
      ? cupertinoTextSelectionHandleControls
      : materialTextSelectionHandleControls;
  return MatrixUtils.transformPoint(
        selection.getTransformTo(null),
        point.localPosition,
      ) -
      controls.getHandleAnchor(point.handleType, point.lineHeight) +
      controls.getHandleSize(point.lineHeight).center(Offset.zero);
}

Offset _word(WidgetTester tester) {
  final root = tester.renderObject<RenderBox>(find.byType(FlowContentViewport));
  final viewport = tester.getRect(find.byType(FlowContentViewport));
  Offset? nearest;
  var distance = double.infinity;
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    for (final match in RegExp(
      'Reading',
    ).allMatches(paragraph.text.toPlainText())) {
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: match.start, extentOffset: match.end),
      )) {
        final point = paragraph.localToGlobal(box.toRect().center);
        if (!viewport.deflate(24).contains(point)) continue;
        final hits = BoxHitTestResult();
        root.hitTest(hits, position: root.globalToLocal(point));
        if (!hits.path.any((entry) => identical(entry.target, paragraph))) {
          continue;
        }
        final delta = (point - viewport.center).distanceSquared;
        if (delta < distance) {
          nearest = point;
          distance = delta;
        }
      }
    }
  }
  expect(nearest, isNotNull);
  return nearest!;
}

bool _crossesChapter(WidgetTester tester, {int minimum = 2}) {
  final range = _range(tester);
  if (range == null) return false;
  final renderer = tester.widget<FlowChapterRenderer>(
    find.byType(FlowChapterRenderer),
  );
  final chapters = <int>{};
  var cursor = renderer.windowTextIndex!.start;
  for (final part in renderer.contentParts!) {
    final end = cursor + FlowTextIndex.normalize(part.text).length;
    if (range.start < end && range.end > cursor) chapters.add(part.index);
    cursor = end;
  }
  return chapters.length >= minimum;
}

Future<void> _highlight(WidgetTester tester, {required bool mouse}) async {
  if (mouse) {
    final viewport = tester.getRect(find.byType(FlowContentViewport));
    final selection = _selection(tester);
    final transform = selection.getTransformTo(null);
    final visible = selection.value.selectionRects
        .map((r) => MatrixUtils.transformRect(transform, r).intersect(viewport))
        .where((r) => !r.isEmpty)
        .toList();
    expect(visible, isNotEmpty);
    visible.sort(
      (a, b) => (a.center - viewport.center).distanceSquared.compareTo(
        (b.center - viewport.center).distanceSquared,
      ),
    );
    final target = visible.firstWhere(
      (rect) => tester
          .hitTestOnBinding(rect.center)
          .path
          .any((entry) => entry.target is RenderParagraph),
    );
    await tester.tapAt(
      target.center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
  }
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

void main() {
  setUpAll(loadSourcePreviewFonts);
  testWidgets('跳转加载期间旧窗口的测量和拖选不能覆盖新的朗读位置', (tester) async {
    final source = _Session();
    final positions = <(int, int)>[];
    final pages = <FlowPagination>[];
    Widget app(int chapter, int offset) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: FlowBookSelectionView(
          session: source,
          initialPosition: TextOffsetLocator(
            chapterIndex: chapter,
            offset: 0,
            textRange: FlowTextIndex(
              source.chapters[chapter],
            ).range(offset, offset + 1),
          ),
          positionRequest: chapter,
          preferences: TextReadingPreferences.defaults,
          onPositionChanged: (position) =>
              positions.add((position.chapterIndex, position.textRange!.start)),
          onChapterSelected: (_) {},
          onPaginationChanged: pages.add,
        ),
      ),
    );
    await tester.pumpWidget(app(0, 43));
    await tester.pumpAndSettle();
    expect(positions.last, (0, 43));
    positions.clear();

    final old = tester.widget<FlowChapterRenderer>(
      find.byType(FlowChapterRenderer),
    );
    final lastPage = pages.last;
    pages.clear();
    final pending = source.pending = Completer<FlowChapterWindow>();
    await tester.pumpWidget(app(1, 0));
    old.onPositionChanged(old.initialPosition);
    expect(positions, isEmpty);
    old.onPaginationChanged!(lastPage);
    expect(pages, isEmpty);

    final index = old.windowTextIndex!;
    final drag = FlowSelectionBoundaryRequest(
      direction: 1,
      range: index.range(index.start, index.start + 5),
    );
    final expansion = old.onSelectionBoundary!(drag);
    drag.cancel();
    expect(await expansion, isFalse);

    pending.complete(source.windows[1].first);
    await tester.pumpAndSettle();
    expect(positions, isNotEmpty);
    expect(positions, everyElement((1, 0)));
    expect(pages, isNotEmpty);

    // 下一次跨章跳转失败，仍可接收当前章节的分页和位置。
    final current = tester.widget<FlowChapterRenderer>(
      find.byType(FlowChapterRenderer),
    );
    final currentPage = pages.last;
    source.failNext = true;
    await tester.pumpWidget(app(2, 10));
    await tester.pumpAndSettle();
    positions.clear();
    pages.clear();
    current.onPaginationChanged!(currentPage);
    current.onPositionChanged(current.initialPosition);
    expect(pages, hasLength(1));
    expect(positions, [(1, 0)]);
  });

  for (final layout in [
    (mode: TextReadingMode.paged, spread: false),
    (mode: TextReadingMode.scroll, spread: false),
    (mode: TextReadingMode.paged, spread: true),
  ]) {
    testWidgets(
      'one selection includes an entire middle chapter layout=$layout',
      (tester) async {
        tester.view.physicalSize = const Size(820, 600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final source = _Session(chapterCount: 5);
        final index = FlowTextIndex(source.chapters[1]);
        final start = source.chapterWindows(1).start(1);
        ReadingLocator? saved;
        String? quote;
        await tester.pumpWidget(
          MaterialApp(
            theme: sourcePreviewTheme(ThemeData()),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FlowBookSelectionView(
                session: source,
                initialPosition: TextOffsetLocator(
                  chapterIndex: 1,
                  offset: 0,
                  textRange: index.range(start, start),
                ),
                preferences: TextReadingPreferences(
                  mode: layout.mode,
                  doublePage: layout.spread,
                ),
                onPositionChanged: (_) {},
                onChapterSelected: (_) {},
                onPaginationChanged: (_) {},
                onAnnotate: (locator, text, _) async {
                  saved = locator;
                  quote = text;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.longPressAt(_word(tester));
        await tester.pumpAndSettle();
        final seed = _range(tester)!;
        final gesture = await tester.startGesture(_handle(tester, false));
        final bounds = tester.getRect(find.byType(FlowContentViewport));
        await gesture.moveTo(
          layout.mode == TextReadingMode.scroll
              ? Offset(bounds.center.dx, bounds.bottom - 5)
              : Offset(bounds.right - 5, bounds.center.dy),
        );
        await tester.pump();
        await gesture.moveBy(const Offset(0, 1));
        await tester.pump();
        for (
          var turn = 0;
          turn < 60 && !_crossesChapter(tester, minimum: 3);
          turn++
        ) {
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pumpAndSettle();
        }
        expect(_crossesChapter(tester, minimum: 3), isTrue);
        await gesture.up();
        await tester.pumpAndSettle();
        await _highlight(tester, mouse: false);
        final ranges = (saved! as TextMultiChapterLocator).ranges;
        expect(ranges.map((range) => range.chapterIndex), [1, 2, 3]);
        expect(ranges.first.textRange!.start, seed.start);
        expect(
          ranges.first.textRange!.end,
          FlowTextIndex(source.chapters[1]).end,
        );
        expect(ranges[1].textRange!.start, 0);
        expect(ranges[1].textRange!.end, FlowTextIndex(source.chapters[2]).end);
        expect(ranges.last.textRange!.start, 0);
        expect(
          quote,
          ranges
              .map(
                (range) =>
                    FlowTextIndex(source.chapters[range.chapterIndex])
                        .textFor(range.textRange!)!,
              )
              .join('\n'),
        );
        expect(source.fullReads, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets('cross-chapter highlight width=$width dark=$dark', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final source = _Session();
        final first = FlowTextIndex(source.chapters[1]);
        final second = FlowTextIndex(source.chapters[2]);
        final locator = TextMultiChapterLocator([
          TextOffsetLocator(
            chapterIndex: 1,
            offset: 0,
            textRange: first.range(first.end - 130, first.end),
          ),
          TextOffsetLocator(
            chapterIndex: 2,
            offset: 0,
            textRange: second.range(0, 130),
          ),
        ]);
        final annotation = ReadingAnnotation(
          id: 'one-cross-chapter',
          publicationId: 'book',
          locator: locator,
          quote:
              '${first.textFor(locator.ranges.first.textRange!)}\n${second.textFor(locator.ranges.last.textRange!)}',
          color: AnnotationColor.blue,
          note: 'One note',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        );
        FlowBookSelectionPart part(int chapter, int window) =>
            FlowBookSelectionPart.fromWindow(
              loaded: source.windows[chapter][window],
              directory: source.chapterWindows(chapter),
              header: source.chapters[chapter],
              window: window,
            );
        final band = FlowBookSelectionBand(
          key: 'visual:band',
          revision: 'visual',
          parts: [part(1, 3), part(2, 0)],
          start: source.chapterWindows(1).start(3),
        );
        final capture = Key('cross-chapter-$width-$dark');
        await tester.pumpWidget(
          MaterialApp(
            theme: sourcePreviewTheme(dark ? ThemeData.dark() : ThemeData()),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: RepaintBoundary(
                key: capture,
                child: FlowChapterRenderer(
                  chapter: band.content,
                  contentParts: band.contentParts,
                  windowTextIndex: band.index,
                  showChapterTitle: false,
                  initialPosition: TextOffsetLocator(
                    chapterIndex: 1,
                    offset: 0,
                    textRange: band.index.range(band.start, band.start),
                  ),
                  annotations: band.annotations([
                    ResolvedReadingHighlight(
                      annotation,
                      AnnotationResolution.valid,
                    ),
                  ]),
                  preferences: TextReadingPreferences(
                    mode: TextReadingMode.scroll,
                    appearance: dark
                        ? TextReadingAppearance.dark
                        : TextReadingAppearance.light,
                  ),
                  onPositionChanged: (_) {},
                  onChapterSelected: (_) {},
                  onPaginationChanged: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final expanded = tester.widget<FlowChapterRenderer>(
          find.byType(FlowChapterRenderer),
        );
        expect(expanded.contentParts!.map((part) => part.index).toSet(), {
          1,
          2,
        });
        expect(
          expanded.annotations
              .where((part) => part.annotation?.id == annotation.id)
              .length,
          2,
        );
        await captureSourcePreview(
          tester,
          capture,
          '/tmp/fbooks-cross-chapter-highlight-$width-$dark.png',
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
  testWidgets(
    'prepending another chapter preserves the same source glyph pixel',
    (tester) async {
      final source = _Session();
      FlowBookSelectionPart part(int window) =>
          FlowBookSelectionPart.fromWindow(
            loaded: source.windows[1][window],
            directory: source.chapterWindows(1),
            header: source.chapters[1],
            window: window,
          );
      final before = FlowBookSelectionBand(
        key: 'pixel:band',
        revision: 'pixel',
        parts: [part(0), part(1), part(2)],
      );
      final anchor = source.chapterWindows(1).start(1);
      Widget app(FlowBookSelectionBand band, int shift) => MaterialApp(
        theme: sourcePreviewTheme(ThemeData()),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlowChapterRenderer(
            chapter: band.content,
            contentParts: band.contentParts,
            windowTextIndex: band.index,
            showChapterTitle: band.parts.first.index.start == 0,
            selectionCoordinateShift: shift == 0
                ? null
                : (epoch: 1, delta: shift),
            initialPosition: TextOffsetLocator(
              chapterIndex: 1,
              offset: 0,
              chapterId: band.key,
              textRange: band.index.range(anchor + shift, anchor + shift),
            ),
            preferences: const TextReadingPreferences(
              mode: TextReadingMode.scroll,
            ),
            onSelectionBoundary: (_) async => false,
            onPositionChanged: (_) {},
            onChapterSelected: (_) {},
            onPaginationChanged: (_) {},
          ),
        ),
      );
      await tester.pumpWidget(app(before, 0));
      await tester.pumpAndSettle();
      Offset glyph() {
        final paragraph = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .singleWhere(
              (paragraph) =>
                  paragraph.text.toPlainText().contains('Chapter 1 line 0.'),
            );
        final box = paragraph
            .getBoxesForSelection(
              const TextSelection(baseOffset: 0, extentOffset: 1),
            )
            .first;
        return paragraph.localToGlobal(box.toRect().center);
      }

      final original = glyph();
      final after = (await before.expand(source, -1, isActive: () => true))!;
      expect(after.coordinateShift, greaterThan(0));
      await tester.pumpWidget(app(after.band, after.coordinateShift));
      await tester.pumpAndSettle();
      expect(glyph().dx, closeTo(original.dx, .1));
      expect(glyph().dy, closeTo(original.dy, .1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final fail in [false, true]) {
    testWidgets(
      'select all uses exactly the complete source chapter fail=$fail',
      (tester) async {
        final source = _Session()..failFull = fail;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FlowBookSelectionView(
                session: source,
                initialPosition: const TextOffsetLocator(
                  chapterIndex: 1,
                  offset: 0,
                ),
                preferences: TextReadingPreferences.defaults,
                onPositionChanged: (_) {},
                onChapterSelected: (_) {},
                onPaginationChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final before = tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .windowTextIndex!;
        Actions.invoke(
          tester.element(find.byType(SelectionArea)),
          const SelectAllTextIntent(SelectionChangedCause.keyboard),
        );
        await tester.pumpAndSettle();
        expect(source.fullReads, [1]);
        final renderer = tester.widget<FlowChapterRenderer>(
          find.byType(FlowChapterRenderer),
        );
        if (fail) {
          expect(renderer.windowTextIndex, same(before));
          expect(_range(tester), isNull);
        } else {
          expect(renderer.contentParts!.single.index, 1);
          expect(
            FlowTextIndex.normalize(
              _selection(tester).getSelectedContent()!.plainText,
            ),
            FlowTextIndex(source.chapters[1]).text,
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  for (final navigate in [false, true]) {
    testWidgets(
      'cancelled boundary and late read preserve source navigate=$navigate',
      (tester) async {
        final source = _Session();
        Widget app({int request = 0}) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FlowBookSelectionView(
              session: source,
              initialPosition: const TextOffsetLocator(
                chapterIndex: 1,
                offset: 0,
              ),
              positionRequest: request,
              preferences: TextReadingPreferences.defaults,
              onPositionChanged: (_) {},
              onChapterSelected: (_) {},
              onPaginationChanged: (_) {},
            ),
          ),
        );
        await tester.pumpWidget(app());
        await tester.pumpAndSettle();
        FlowChapterRenderer renderer() => tester.widget<FlowChapterRenderer>(
          find.byType(FlowChapterRenderer),
        );
        final before = renderer();
        final index = before.windowTextIndex!;
        final request = FlowSelectionBoundaryRequest(
          direction: 1,
          range: index.range(index.start, index.start + 5),
        );
        final pending = source.pending = Completer<FlowChapterWindow>();
        final expansion = before.onSelectionBoundary!(request);
        if (navigate) {
          await tester.pumpWidget(app(request: 1));
          await tester.pumpAndSettle();
        } else {
          request.cancel();
        }
        final target = source.reads.last;
        pending.complete(source.windows[target.$1][target.$2]);
        expect(await expansion, isFalse);
        await tester.pumpAndSettle();
        expect(renderer().contentParts!.map((part) => part.index).toSet(), {1});
        if (!navigate) expect(renderer().windowTextIndex, same(index));
        // 一次读取失败不改变旧正文；下一次新请求仍可扩展同一边界。
        final current = renderer().windowTextIndex!;
        FlowSelectionBoundaryRequest next() => FlowSelectionBoundaryRequest(
          direction: 1,
          range: current.range(current.start, current.start + 5),
        );
        source.failNext = true;
        expect(await renderer().onSelectionBoundary!(next()), isFalse);
        await tester.pumpAndSettle();
        expect(renderer().windowTextIndex, same(current));
        expect(await renderer().onSelectionBoundary!(next()), isTrue);
        await tester.pumpAndSettle();
        expect(source.fullReads, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  final mobile = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });
  for (final layout in [
    (mode: TextReadingMode.paged, spread: false),
    (mode: TextReadingMode.scroll, spread: false),
    (mode: TextReadingMode.paged, spread: true),
  ]) {
    for (final rtl in [false, true]) {
      for (final input in ['start', 'end', 'touch', 'mouse']) {
        for (final direction
            in input == 'start'
                ? [-1]
                : input == 'end'
                ? [1]
                : [-1, 1]) {
          testWidgets(
            'one cross-chapter selection input=$input direction=$direction rtl=$rtl layout=$layout',
            (tester) async {
              tester.view.physicalSize = const Size(820, 600);
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              final source = _Session();
              final middle = source.chapterWindows(1);
              final index = FlowTextIndex(source.chapters[1]);
              ReadingLocator? annotation;
              String? quote;
              TextOffsetLocator? reading;
              await tester.pumpWidget(
                MaterialApp(
                  theme: sourcePreviewTheme(ThemeData()),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: Scaffold(
                    body: FlowBookSelectionView(
                      session: source,
                      initialPosition: TextOffsetLocator(
                        chapterIndex: 1,
                        offset: 0,
                        chapterId: index.chapterKey,
                        textRange: index.range(
                          middle.start(1),
                          middle.start(1),
                        ),
                      ),
                      preferences: TextReadingPreferences(
                        mode: layout.mode,
                        doublePage: layout.spread,
                        direction: rtl
                            ? FlowReadingDirection.rightToLeft
                            : FlowReadingDirection.leftToRight,
                      ),
                      onPositionChanged: (value) => reading = value,
                      onChapterSelected: (_) {},
                      onPaginationChanged: (_) {},
                      onAnnotate: (locator, text, _) async {
                        annotation = locator;
                        quote = text;
                      },
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();
              final body = input == 'touch' || input == 'mouse';
              final point = _word(tester);
              TextRange? seed;
              late TestGesture gesture;
              if (body) {
                gesture = await tester.startGesture(
                  point,
                  kind: input == 'mouse'
                      ? PointerDeviceKind.mouse
                      : PointerDeviceKind.touch,
                );
                await tester.pump(const Duration(milliseconds: 600));
                seed = _range(tester);
              } else {
                await tester.longPressAt(point);
                await tester.pumpAndSettle();
                seed = _range(tester)!;
                gesture = await tester.startGesture(
                  _handle(tester, input == 'start'),
                );
              }
              final bounds = tester.getRect(find.byType(FlowContentViewport));
              final edge = layout.mode == TextReadingMode.scroll
                  ? Offset(
                      bounds.center.dx,
                      direction < 0 ? bounds.top + 5 : bounds.bottom - 5,
                    )
                  : Offset(
                      (direction > 0) != rtl
                          ? bounds.right - 5
                          : bounds.left + 5,
                      bounds.center.dy,
                    );
              await gesture.moveTo(edge);
              await tester.pump();
              await gesture.moveBy(const Offset(0, 1));
              await tester.pump();
              for (
                var turn = 0;
                turn < 40 && !_crossesChapter(tester);
                turn++
              ) {
                await tester.pump(const Duration(milliseconds: 500));
                await tester.pumpAndSettle();
              }
              expect(_crossesChapter(tester), isTrue);
              expect(source.fullReads, isEmpty);
              await gesture.up();
              await tester.pumpAndSettle();
              final released = _range(tester)!;
              final reads = List<(int, int)>.of(source.reads);
              final position = reading!;
              expect(position.textRange!.chapterKey, startsWith('source:'));
              await tester.pump(const Duration(seconds: 2));
              await tester.pumpAndSettle();
              expect(source.reads, reads);
              expect(_range(tester)!.start, released.start);
              expect(_range(tester)!.end, released.end);
              await _highlight(tester, mouse: input == 'mouse');
              expect(annotation, isA<TextMultiChapterLocator>());
              final ranges = (annotation! as TextMultiChapterLocator).ranges;
              expect(
                ranges.map((r) => r.chapterIndex),
                direction > 0 ? [1, 2] : [0, 1],
              );
              for (final part in ranges) {
                final sourceIndex = FlowTextIndex(
                  source.chapters[part.chapterIndex],
                );
                expect(
                  sourceIndex.validate(part.textRange!),
                  TextRangeStatus.resolved,
                );
              }
              final expectedQuote = ranges
                  .map(
                    (r) =>
                        FlowTextIndex(source.chapters[r.chapterIndex])
                            .textFor(r.textRange!)!,
                  )
                  .join('\n');
              expect(quote, expectedQuote);
              if (seed != null && !body) {
                expect(
                  direction < 0
                      ? ranges.last.textRange!.end
                      : ranges.first.textRange!.start,
                  direction < 0 ? seed.end : seed.start,
                );
              }
              expect(tester.takeException(), isNull);
              await tester.pumpWidget(const SizedBox());
            },
            variant: input == 'mouse'
                ? TargetPlatformVariant.only(TargetPlatform.macOS)
                : mobile,
          );
        }
      }
    }
  }
}
