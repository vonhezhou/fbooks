import 'dart:async';

import '../../../support/source_visual_capture.dart';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/features/reader/presentation/flow_spread_selection.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/cupertino.dart'
    show
        cupertinoTextSelectionHandleControls,
        CupertinoTextSelectionToolbarButton;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

StaticSelectionContainerDelegate _selection(WidgetTester tester) =>
    tester
            .widgetList<SelectionContainer>(find.byType(SelectionContainer))
            .firstWhere((w) => w.child is Listener)
            .delegate!
        as StaticSelectionContainerDelegate;

TextRange _sourceRange(WidgetTester tester) {
  final raw = _selection(tester).getSelection()!;
  return tester
      .widget<FlowTextSelection>(find.byType(FlowTextSelection))
      .resolveRange(
        raw.startOffset,
        raw.endOffset,
        _selection(tester).getSelectedContent()!.plainText,
      )!;
}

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

Future<void> _showMouseSelectionMenu(WidgetTester tester) async {
  final viewport = tester.widget<FlowContentViewport>(
    find.byType(FlowContentViewport),
  );
  final bounds = viewport.pagePadding.deflateRect(
    tester.getRect(find.byType(FlowContentViewport)),
  );
  final delegate = _selection(tester);
  final transform = delegate.getTransformTo(null);
  final visible =
      delegate.value.selectionRects
          .map((r) => MatrixUtils.transformRect(transform, r).intersect(bounds))
          .where((r) => !r.isEmpty)
          .toList()
        ..sort(
          (a, b) => (a.center - bounds.center).distanceSquared.compareTo(
            (b.center - bounds.center).distanceSquared,
          ),
        );
  expect(visible, isNotEmpty);
  expect(
    tester
        .hitTestOnBinding(visible.first.center)
        .path
        .any((e) => e.target is RenderParagraph),
    isTrue,
  );
  await tester.tapAt(
    visible.first.center,
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await tester.pumpAndSettle();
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
  expect(
    (Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio))
        .contains(tester.getCenter(find.text('Highlight'))),
    isTrue,
    reason: '高亮按钮必须位于可点击的视口内，包括折叠菜单',
  );
  await tester.tap(find.text('Highlight'));
  await tester.pumpAndSettle();
}

class _Windows implements FlowChapterWindowReader {
  _Windows(FlowChapter chapter, {int target = 700})
    : pieces = partitionFlowChapter(chapter, targetCharacters: target);
  final List<FlowChapterWindow> pieces;
  final reads = <int>[];
  Future<FlowChapterWindow> Function(int)? onRead;
  @override
  FlowChapterWindowIndex? chapterWindows(int chapter) => pieces.first.index;
  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    reads.add(window);
    return onRead == null ? pieces[window] : await onRead!(window);
  }
}

class _Reader {
  _Reader({
    this.rtl = false,
    this.mode = TextReadingMode.paged,
    this.doublePage = false,
    this.legacy = false,
    this.windowed = false,
    this.windowTarget = 700,
  });
  final bool rtl;
  final TextReadingMode mode;
  final bool doublePage;
  final bool legacy;
  final bool windowed;
  final int windowTarget;
  int revision = 0;
  double fontSize = 18;
  Size viewSize = const Size(390, 600);
  Brightness brightness = Brightness.light;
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
  late final windows = _Windows(chapter, target: windowTarget);
  int fullReads = 0;
  final snapshots = FlowPageSnapshotController();
  String? annotationQuote;
  TextReadingPreferences get preferences => TextReadingPreferences(
    mode: mode,
    doublePage: doublePage,
    direction: rtl
        ? FlowReadingDirection.rightToLeft
        : FlowReadingDirection.leftToRight,
    fontSize: fontSize,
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
        snapshotController: snapshots,
        windows: windows.chapterWindows(0)!,
        loadChapter: () async {
          fullReads++;
          return chapter;
        },
        initialPosition: position,
        positionRequest: revision,
        preferences: preferences,
        onPositionChanged: (value) {
          observedPosition = value;
          onObservedPosition?.call();
        },
        onChapterSelected: (_) {},
        onPaginationChanged: (value) => pages = value,
        onAnnotate: (locator, quote, _) async => annotate(locator, quote),
      );
    }
    return FlowChapterRenderer(
      chapter: chapter,
      snapshotController: snapshots,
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
  TextOffsetLocator? observedPosition;
  VoidCallback? onObservedPosition;

  Widget app() => MaterialApp(
    theme: sourcePreviewTheme(ThemeData(brightness: brightness)),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: legacy || windowed
          ? body
          : FlowContentViewport(
              position: position,
              snapshotController: snapshots,
              mode: mode,
              doublePage: doublePage,
              rightToLeft: rtl,
              pagePadding: const EdgeInsets.all(24),
              textIndex: index,
              contentRevision: (text, revision),
              onPositionChanged: (value) {
                observedPosition = value;
                onObservedPosition?.call();
              },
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
    tester.view.physicalSize = viewSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(pages!.pageCount, greaterThan(3));
  }

  Future<void> mountMiddle(
    WidgetTester tester, {
    bool selectText = true,
  }) async {
    final middle = windows.chapterWindows(0)!.start(2);
    position = TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
      chapterId: index.chapterKey,
      textRange: index.range(middle, middle),
    );
    await mount(tester);
    if (selectText) await select(tester);
  }

  Future<void> dwellUntilRead(WidgetTester tester, int previousReads) async {
    final limit = pages!.pageCount;
    for (
      var turn = 0;
      turn < limit && windows.reads.length == previousReads;
      turn++
    ) {
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }
    expect(windows.reads.length, greaterThan(previousReads));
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

  Offset bodyEdge(WidgetTester tester, int direction) {
    final bounds = doublePage
        ? tester.getRect(find.byType(FlowContentViewport))
        : viewport(tester);
    return mode == TextReadingMode.scroll
        ? Offset(
            bounds.center.dx,
            direction > 0 ? bounds.bottom - 5 : bounds.top + 5,
          )
        : Offset(
            (direction > 0) != rtl ? bounds.right - 5 : bounds.left + 5,
            bounds.center.dy,
          );
  }

  Future<({TestGesture gesture, TextRange? seed})> dragBody(
    WidgetTester tester, {
    bool mouse = false,
    int direction = 1,
    bool alt = false,
  }) async {
    if (alt) await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    final gesture = await tester.startGesture(
      wordPoint(tester),
      kind: mouse ? PointerDeviceKind.mouse : PointerDeviceKind.touch,
    );
    if (!alt) await tester.pump(const Duration(milliseconds: 600));
    final seed = mouse ? null : _sourceRange(tester);
    await gesture.moveTo(bodyEdge(tester, direction));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 1));
    await tester.pump();
    return (gesture: gesture, seed: seed);
  }

  Future<TestGesture> drag(
    WidgetTester tester, {
    bool start = false,
    int direction = 1,
  }) async {
    final bounds = doublePage
        ? tester.getRect(find.byType(FlowContentViewport))
        : viewport(tester);
    final gesture = await tester.startGesture(_handle(tester, start: start));
    await gesture.moveTo(
      mode == TextReadingMode.scroll && windowed
          ? Offset(
              bounds.center.dx,
              direction > 0 ? bounds.bottom - 5 : bounds.top + 5,
            )
          : Offset(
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

class _ShortPageSpreadReader extends _Reader {
  _ShortPageSpreadReader({required super.rtl})
    : super(windowed: true, doublePage: true, windowTarget: 1000);

  @override
  TextReadingPreferences get preferences =>
      super.preferences.copyWith(lineHeight: .9);

  late final parsed = parseFlowHtml(
    '<html><body><div style="margin:0 24px">${List.generate(60, (i) => '<p dir="${rtl ? 'rtl' : 'ltr'}">${rtl ? 'سطر $i. مرحبا بكم في القراءة العربية الجميلة اليوم نحفظ موضع النص بدقة. مرحبا بكم في القراءة العربية الجميلة اليوم نحفظ موضع النص بدقة.' : 'Line $i. Reading words preserve their exact source positions. Reading words preserve their exact source positions.'}</p>').join()}</div></body></html>',
  );

  @override
  FlowChapter get chapter => _nativeChapter;

  late final _nativeChapter = FlowChapter(
    index: 0,
    title: 'Paging acceptance',
    sourceKey: 'native-spread',
    text: parsed.text,
    blocks: parsed.blocks,
  );
}

class _NativeSpreadReader extends _Reader {
  _NativeSpreadReader({required super.rtl})
    : super(windowed: true, doublePage: true, windowTarget: 400);
  late final parsed = parseFlowHtml(
    '<html><body><div style="margin:0 36px">${List.generate(60, (i) => '<p dir="${rtl ? 'rtl' : 'ltr'}">${rtl ? 'سطر $i. ${'مرحبا بكم في القراءة العربية الجميلة اليوم نحفظ موضع النص بدقة. ' * 2}' : 'Line $i. ${'Reading words preserve their exact source positions. ' * 2}'}</p>').join()}</div></body></html>',
  );
  @override
  FlowChapter get chapter => _nativeChapter;
  late final _nativeChapter = FlowChapter(
    index: 0,
    title: 'Paging acceptance',
    sourceKey: 'paging:synthetic',
    text: parsed.text,
    blocks: parsed.blocks,
  );
}

class _MixedReader extends _Reader {
  _MixedReader({
    required super.rtl,
    required super.mode,
    required super.doublePage,
  }) : super(windowed: true);

  late final parsed = parseFlowHtml(
    '<html><body>${List.generate(80, (i) => i.isEven ? '<p dir="rtl">سطر $i. مرحبا بكم في القراءة العربية <span dir="ltr">Reading ABC-$i 123 words.</span> نحفظ موضع النص بدقة.</p>' : '<p dir="ltr">Line $i. Reading words preserve <span dir="rtl">القراءة العربية ١٢٣</span> their exact source positions.</p>').join()}</body></html>',
  );

  @override
  FlowChapter get chapter => _mixedChapter;

  late final _mixedChapter = FlowChapter(
    index: 0,
    title: 'Mixed direction windows',
    sourceKey: 'mixed-direction-windows',
    text: parsed.text,
    blocks: parsed.blocks,
  );
}

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1280, 900),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets('cross-window menu stays usable $size $brightness', (
        tester,
      ) async {
        final reader =
            _Reader(windowed: true, rtl: true, mode: TextReadingMode.scroll)
              ..viewSize = size
              ..brightness = brightness;
        await reader.mountMiddle(tester);
        final oldEnd = tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .windowTextIndex!
            .end;
        final reads = reader.windows.reads.length;
        final gesture = await reader.drag(tester);
        await reader.dwellUntilRead(tester, reads);
        await gesture.up();
        await tester.pumpAndSettle();
        final raw = _selection(tester).getSelection()!;
        final range = tester
            .widget<FlowTextSelection>(find.byType(FlowTextSelection))
            .resolveRange(
              raw.startOffset,
              raw.endOffset,
              _selection(tester).getSelectedContent()!.plainText,
            )!;
        expect(range.end, greaterThan(oldEnd));
        await _highlight(tester);
        expect(
          reader.index.textFor(reader.annotation!),
          reader.annotationQuote,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  final platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });
  testWidgets(
    'overlapping Android bidi handles keep the visually pressed endpoint',
    (tester) async {
      const text = 'Prefix ع Suffix words.';
      final index = FlowTextIndex(
        const FlowChapter(index: 0, title: '', text: text),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: sourcePreviewTheme(
            ThemeData(platform: TargetPlatform.android),
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FlowTextSelection(
              resolveRange: (start, end, quote) =>
                  index.selectionRange([text], start, end, quote),
              onAnnotate: (_, _) {},
              onSelectionPageTurn: (_) => false,
              child: const SizedBox.expand(
                child: Padding(
                  padding: EdgeInsets.all(100),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                      text,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byType(RichText).last,
      );
      final offset = text.indexOf('ع');
      final glyph = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: offset, extentOffset: offset + 1),
          )
          .single;
      await tester.longPressAt(paragraph.localToGlobal(glyph.toRect().center));
      await tester.pumpAndSettle();
      final seed = _sourceRange(tester);
      final fixedRawEnd = _selection(tester).getSelection()!.endOffset;
      final first = _handle(tester, start: true);
      final last = _handle(tester, start: false);
      expect((first - last).distance, inExclusiveRange(.1, 24));
      final gesture = await tester.startGesture(first);
      await gesture.moveBy(const Offset(-50, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-10, 0));
      await tester.pumpAndSettle();
      expect(
        _selection(tester).getSelection()?.endOffset,
        fixedRawEnd,
        reason: '被按下的起始手柄只能移动起点',
      );
      expect(_sourceRange(tester).end, seed.end);
      expect(_sourceRange(tester).start, lessThan(seed.start));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_sourceRange(tester).end, seed.end);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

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
            'mixed bidi window selection input=$input direction=$direction rtl=$rtl layout=$layout',
            (tester) async {
              final reader = _MixedReader(
                rtl: rtl,
                mode: layout.mode,
                doublePage: layout.spread,
              )..viewSize = const Size(820, 600);
              final body = input == 'touch' || input == 'mouse';
              await reader.mountMiddle(tester, selectText: !body);
              final band = tester
                  .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
                  .windowTextIndex!;
              final reads = reader.windows.reads.length;
              final directions = <TextDirection>{};
              for (final paragraph in tester.renderObjectList<RenderParagraph>(
                find.byType(RichText),
              )) {
                final text = paragraph.text.toPlainText();
                if (!text.contains('Reading') || !text.contains('القراءة')) {
                  continue;
                }
                directions.addAll(
                  paragraph
                      .getBoxesForSelection(
                        TextSelection(baseOffset: 0, extentOffset: text.length),
                      )
                      .map((box) => box.direction),
                );
              }
              expect(directions, containsAll(TextDirection.values));
              TextRange? seed = body ? null : _sourceRange(tester);
              late final TestGesture gesture;
              if (body) {
                final drag = await reader.dragBody(
                  tester,
                  mouse: input == 'mouse',
                  direction: direction,
                );
                gesture = drag.gesture;
                seed = drag.seed;
              } else {
                gesture = await reader.drag(
                  tester,
                  start: input == 'start',
                  direction: direction,
                );
              }
              await reader.dwellUntilRead(tester, reads);
              await tester.pump(const Duration(milliseconds: 500));
              await tester.pumpAndSettle();
              final range = _sourceRange(tester);
              expect(
                direction < 0 ? range.start : range.end,
                direction < 0 ? lessThan(band.start) : greaterThan(band.end),
              );
              if (seed != null) {
                if (body) {
                  expect(range.start, lessThanOrEqualTo(seed.start));
                  expect(range.end, greaterThanOrEqualTo(seed.end));
                } else {
                  expect(
                    input == 'start' ? range.end : range.start,
                    input == 'start' ? seed.end : seed.start,
                  );
                }
              }
              expect(
                FlowTextIndex.normalize(
                  _selection(tester).getSelectedContent()!.plainText,
                ),
                FlowTextIndex.normalize(reader.index.textFor(range)!),
              );
              expect(reader.fullReads, 0);
              await gesture.up();
              await tester.pumpAndSettle();
              final released = _sourceRange(tester);
              final releasedReads = List<int>.of(reader.windows.reads);
              await tester.pump(const Duration(seconds: 2));
              await tester.pumpAndSettle();
              expect(reader.windows.reads, releasedReads);
              expect(_sourceRange(tester).start, released.start);
              expect(_sourceRange(tester).end, released.end);
              if (input == 'mouse') await _showMouseSelectionMenu(tester);
              await _highlight(tester);
              expect(reader.annotation!.start, released.start);
              expect(reader.annotation!.end, released.end);
              expect(
                reader.index.textFor(reader.annotation!),
                reader.annotationQuote,
              );
              expect(tester.takeException(), isNull);
              await tester.pumpWidget(const SizedBox());
            },
            variant: input == 'mouse'
                ? TargetPlatformVariant.only(TargetPlatform.macOS)
                : platforms,
          );
        }
      }
    }
  }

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

  for (final mode in [TextReadingMode.paged, TextReadingMode.scroll]) {
    for (final rtl in [false, true]) {
      for (final taps in [2, 3]) {
        testWidgets(
          'Alt mouse boundary selection preserves its origin taps=$taps mode=$mode rtl=$rtl',
          (tester) async {
            final reader = _Reader(windowed: true, rtl: rtl, mode: mode);
            await reader.mountMiddle(tester, selectText: false);
            final point = reader.wordPoint(tester);
            await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
            for (var i = 1; i < taps; i++) {
              await tester.tapAt(point, kind: PointerDeviceKind.mouse);
              await tester.pump(const Duration(milliseconds: 30));
            }
            final gesture = await tester.startGesture(
              point,
              kind: PointerDeviceKind.mouse,
            );
            await tester.pump(const Duration(milliseconds: 30));
            final seed = _sourceRange(tester);
            final text = _selection(tester).getSelectedContent()!.plainText;
            if (taps == 2) {
              expect(text, rtl ? 'القراءة' : 'Reading');
            } else {
              expect(text, contains(rtl ? 'مرحبا' : 'Line'));
              expect(text.length, greaterThan(30));
            }
            final reads = reader.windows.reads.length;
            await gesture.moveTo(reader.bodyEdge(tester, 1));
            await tester.pump();
            await gesture.moveBy(const Offset(0, 1));
            await tester.pump();
            await reader.dwellUntilRead(tester, reads);
            expect(_sourceRange(tester).start, seed.start);
            await gesture.moveTo(reader.bodyEdge(tester, -1));
            await tester.pump();
            final limit = reader.pages!.pageCount;
            for (
              var i = 0;
              i < limit && _sourceRange(tester).start >= seed.start;
              i++
            ) {
              await tester.pump(const Duration(milliseconds: 500));
              await tester.pumpAndSettle();
            }
            expect(_sourceRange(tester).start, lessThan(seed.start));
            expect(_sourceRange(tester).end, seed.end);
            await gesture.up();
            await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
            await tester.pumpAndSettle();
            await _showMouseSelectionMenu(tester);
            await _highlight(tester);
            expect(reader.annotation!.end, seed.end);
            expect(
              reader.index.textFor(reader.annotation!),
              reader.annotationQuote,
            );
            expect(reader.fullReads, 0);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
          },
          variant: TargetPlatformVariant.only(TargetPlatform.macOS),
        );
      }
    }
  }

  testWidgets(
    'logical snapshot captures a selection page before its deferred notification',
    (tester) async {
      final reader = _Reader();
      await reader.mount(tester);
      await reader.select(tester);
      final gesture = await reader.drag(tester);
      final previousPage = reader.pages!.pageIndex;
      int? logicalAtRelease;
      int? publishedAtRelease;
      final released = Completer<void>();
      reader.onObservedPosition = () {
        reader.onObservedPosition = null;
        scheduleMicrotask(() async {
          logicalAtRelease = reader.snapshots.currentPageIndex;
          publishedAtRelease = reader.pages!.pageIndex;
          await gesture.up();
          released.complete();
        });
      };
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(released.isCompleted, isTrue);
      expect(logicalAtRelease, previousPage + 1);
      expect(publishedAtRelease, previousPage);
      expect(reader.snapshots.currentPageIndex, logicalAtRelease);
      expect(reader.pages!.pageIndex, logicalAtRelease);
      final range = _sourceRange(tester);
      expect(range.end, greaterThan(reader.observedPosition!.textRange!.start));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(reader.snapshots.currentPageIndex, logicalAtRelease);
      expect(_sourceRange(tester).end, range.end);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    variant: platforms,
  );

  for (final rtl in [false, true]) {
    for (final firstFrame in [false, true]) {
      for (final mouse in [false, true]) {
        for (final mode in [TextReadingMode.paged, TextReadingMode.scroll]) {
          for (final up in [false, true]) {
            testWidgets(
              'body movement after window commit preserves the latest range mouse=$mouse mode=$mode up=$up rtl=$rtl firstFrame=$firstFrame',
              (tester) async {
                final reader = _Reader(windowed: true, mode: mode, rtl: rtl);
                await reader.mountMiddle(tester, selectText: false);
                final pending = Completer<FlowChapterWindow>();
                reader.windows.onRead = (w) async =>
                    w == 4 ? await pending.future : reader.windows.pieces[w];
                final reads = reader.windows.reads.length;
                final drag = await reader.dragBody(tester, mouse: mouse);
                await reader.dwellUntilRead(tester, reads);
                final fixedStart = _sourceRange(tester).start;
                final readingSource = reader.observedPosition!.textRange!.start;
                pending.complete(reader.windows.pieces[4]);
                await tester.idle();
                if (firstFrame) await tester.pump();
                final point = reader.wordPoint(tester);
                int? expectedEnd;
                final word = reader.rtl ? 'القراءة' : 'Reading';
                for (final paragraph
                    in tester.renderObjectList<RenderParagraph>(
                      find.byType(RichText),
                    )) {
                  final text = paragraph.text.toPlainText();
                  for (final match in RegExp(word).allMatches(text)) {
                    for (final box in paragraph.getBoxesForSelection(
                      TextSelection(
                        baseOffset: match.start,
                        extentOffset: match.end,
                      ),
                    )) {
                      if ((paragraph.localToGlobal(box.toRect().center) - point)
                              .distance >
                          .01) {
                        continue;
                      }
                      final from = reader.index.text.indexOf(
                        FlowTextIndex.normalize(text),
                      );
                      expect(from, greaterThanOrEqualTo(0));
                      final rawEnd = mouse
                          ? paragraph
                                .getPositionForOffset(
                                  paragraph.globalToLocal(point),
                                )
                                .offset
                          : match.end;
                      expectedEnd =
                          from + FlowTextIndex.normalizedOffset(text, rawEnd);
                    }
                  }
                }
                expect(expectedEnd, isNotNull);

                // 提交后首帧前后，真实指针更新均不能被过渡快照吞掉。
                await drag.gesture.moveTo(point);
                if (up) await drag.gesture.up();
                await tester.pumpAndSettle();
                expect(_sourceRange(tester).start, fixedStart);
                expect(_sourceRange(tester).end, expectedEnd);
                expect(
                  reader.observedPosition!.textRange!.start,
                  readingSource,
                  reason: '离开边缘后不能在已提交窗口上继续翻页',
                );
                final finalReads = List<int>.of(reader.windows.reads);
                await tester.pump(const Duration(seconds: 2));
                await tester.pumpAndSettle();
                expect(reader.windows.reads, finalReads);
                expect(_sourceRange(tester).end, expectedEnd);
                if (!up) await drag.gesture.up();
                await tester.pumpAndSettle();
                if (mouse) await _showMouseSelectionMenu(tester);
                await _highlight(tester);
                expect(reader.annotation!.start, fixedStart);
                expect(reader.annotation!.end, expectedEnd);
                expect(
                  reader.index.textFor(reader.annotation!),
                  reader.annotationQuote,
                );
                expect(reader.fullReads, 0);
                expect(tester.takeException(), isNull);
                await tester.pumpWidget(const SizedBox());
              },
              variant: mouse
                  ? TargetPlatformVariant.only(TargetPlatform.macOS)
                  : platforms,
            );
          }
        }
      }
    }
  }

  for (final pointer in ['handle', 'touch', 'mouse']) {
    testWidgets(
      'selection page handoff remains coherent when released before paint pointer=$pointer',
      (tester) async {
        final reader = _Reader(windowed: true);
        await reader.mountMiddle(tester, selectText: pointer == 'handle');
        final gesture = pointer == 'handle'
            ? await reader.drag(tester)
            : (await reader.dragBody(
                tester,
                mouse: pointer == 'mouse',
              )).gesture;
        final released = Completer<void>();
        TextRange? atRelease;
        int? readingAtRelease;
        reader.onObservedPosition = () {
          reader.onObservedPosition = null;
          // 模拟逻辑切页已提交、页面还未绘制时到达的真实松手事件。
          scheduleMicrotask(() async {
            atRelease = _sourceRange(tester);
            readingAtRelease = reader.observedPosition!.textRange!.start;
            await gesture.up();
            released.complete();
          });
        };
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(released.isCompleted, isTrue);
        expect(atRelease!.end, greaterThan(readingAtRelease!));
        final after = _sourceRange(tester);
        expect(after.start, atRelease!.start);
        expect(after.end, atRelease!.end);
        expect(reader.observedPosition!.textRange!.start, readingAtRelease);
        final selection = tester.widget<FlowTextSelection>(
          find.byType(FlowTextSelection),
        );
        final point = selection.selectionPosition!(after.end, false)!;
        final viewport = tester.widget<FlowContentViewport>(
          find.byType(FlowContentViewport),
        );
        expect(
          viewport.pagePadding
              .deflateRect(reader.viewport(tester))
              .contains(point),
          isTrue,
          reason: '松手后的活动端必须仍在已提交的页中，不能翻页后把选区留在上一页',
        );
        final reads = List<int>.of(reader.windows.reads);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(reader.windows.reads, reads);
        expect(_sourceRange(tester).end, after.end);
        expect(reader.fullReads, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: pointer == 'mouse'
          ? TargetPlatformVariant.only(TargetPlatform.macOS)
          : platforms,
    );
  }

  for (final rtl in [false, true]) {
    testWidgets(
      'mouse reversed selection survives a later wheel scroll rtl=$rtl',
      (tester) async {
        final reader = _Reader(
          windowed: true,
          rtl: rtl,
          mode: TextReadingMode.scroll,
        );
        await reader.mountMiddle(tester, selectText: false);
        final reads = reader.windows.reads.length;
        final drag = await reader.dragBody(tester, mouse: true, direction: -1);
        await reader.dwellUntilRead(tester, reads);
        await drag.gesture.up();
        await tester.pumpAndSettle();
        final range = _sourceRange(tester);
        final scroll = tester.state<ScrollableState>(
          find
              .descendant(
                of: find.byKey(const Key('flow-content-scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        final before = scroll.position.pixels;
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: reader.viewport(tester).center,
            scrollDelta: const Offset(0, 700),
          ),
        );
        await tester.pumpAndSettle();
        expect(scroll.position.pixels - before, greaterThan(600));
        expect(_sourceRange(tester).start, range.start);
        expect(_sourceRange(tester).end, range.end);
        await _showMouseSelectionMenu(tester);
        await _highlight(tester);
        expect(reader.annotation!.start, range.start);
        expect(reader.annotation!.end, range.end);
        expect(
          reader.index.textFor(reader.annotation!),
          reader.annotationQuote,
        );
        expect(reader.fullReads, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  }

  for (final mode in [TextReadingMode.paged, TextReadingMode.scroll]) {
    for (final rtl in [false, true]) {
      testWidgets(
        'Alt mouse selection crosses windows mode=$mode rtl=$rtl',
        (tester) async {
          final reader = _Reader(windowed: true, rtl: rtl, mode: mode);
          await reader.mountMiddle(tester, selectText: false);
          final oldEnd = tester
              .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
              .windowTextIndex!
              .end;
          final reads = reader.windows.reads.length;
          final drag = await reader.dragBody(tester, mouse: true, alt: true);
          await reader.dwellUntilRead(tester, reads);
          expect(_sourceRange(tester).end, greaterThan(oldEnd));
          await drag.gesture.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          await tester.pumpAndSettle();
          final range = _sourceRange(tester);
          final finalReads = List<int>.of(reader.windows.reads);
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();
          expect(reader.windows.reads, finalReads);
          expect(_sourceRange(tester).start, range.start);
          expect(_sourceRange(tester).end, range.end);
          expect(reader.fullReads, 0);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
        variant: TargetPlatformVariant({
          TargetPlatform.macOS,
          TargetPlatform.android,
          TargetPlatform.iOS,
        }),
      );
    }
    for (final mouse in [false, true]) {
      testWidgets(
        'stationary body pointer never starts edge expansion mouse=$mouse mode=$mode',
        (tester) async {
          final reader = _Reader(windowed: true, mode: mode);
          await reader.mountMiddle(tester, selectText: false);
          final reads = List<int>.of(reader.windows.reads);
          final gesture = await tester.startGesture(
            reader.bodyEdge(tester, 1),
            kind: mouse ? PointerDeviceKind.mouse : PointerDeviceKind.touch,
          );
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();
          expect(reader.windows.reads, reads);
          await gesture.up();
          await tester.pumpAndSettle();
          expect(reader.fullReads, 0);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
        variant: mouse
            ? TargetPlatformVariant.only(TargetPlatform.macOS)
            : platforms,
      );
    }
  }

  for (final mode in [TextReadingMode.paged, TextReadingMode.scroll]) {
    for (final rtl in [false, true]) {
      testWidgets(
        'body word selection keeps its origin when reversing after expansion mode=$mode rtl=$rtl',
        (tester) async {
          final reader = _Reader(windowed: true, rtl: rtl, mode: mode);
          await reader.mountMiddle(tester, selectText: false);
          final beforeReads = reader.windows.reads.length;
          final drag = await reader.dragBody(tester);
          final seed = drag.seed!;
          await reader.dwellUntilRead(tester, beforeReads);
          expect(_sourceRange(tester).start, seed.start);
          await drag.gesture.moveTo(reader.bodyEdge(tester, -1));
          await tester.pump();
          final limit = reader.pages!.pageCount;
          for (
            var i = 0;
            i < limit && _sourceRange(tester).start >= seed.start;
            i++
          ) {
            await tester.pump(const Duration(milliseconds: 500));
            await tester.pumpAndSettle();
          }
          final reversed = _sourceRange(tester);
          expect(reversed.start, lessThan(seed.start));
          expect(reversed.end, seed.end);
          await drag.gesture.up();
          await tester.pumpAndSettle();
          await _highlight(tester);
          expect(reader.annotation!.end, seed.end);
          expect(
            reader.index.textFor(reader.annotation!),
            reader.annotationQuote,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
        variant: platforms,
      );
    }
  }

  for (final mouse in [false, true]) {
    for (final mode in [TextReadingMode.paged, TextReadingMode.scroll]) {
      for (final rtl in [false, true]) {
        for (final direction in [-1, 1]) {
          testWidgets(
            'body pointer extends selection over unloaded windows mouse=$mouse mode=$mode rtl=$rtl direction=$direction',
            (tester) async {
              final reader = _Reader(windowed: true, rtl: rtl, mode: mode);
              await reader.mountMiddle(tester, selectText: false);
              final originalBand = tester
                  .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
                  .windowTextIndex!;
              TextRange sourceRange() {
                final raw = _selection(tester).getSelection()!;
                return tester
                    .widget<FlowTextSelection>(find.byType(FlowTextSelection))
                    .resolveRange(
                      raw.startOffset,
                      raw.endOffset,
                      _selection(tester).getSelectedContent()!.plainText,
                    )!;
              }

              int fixedSource() {
                final raw = _selection(tester).getSelection()!;
                final source = sourceRange();
                return raw.startOffset <= raw.endOffset
                    ? source.start
                    : source.end;
              }

              final drag = await reader.dragBody(
                tester,
                mouse: mouse,
                direction: direction,
              );
              final gesture = drag.gesture;
              final seed = drag.seed;
              final fixed = mouse
                  ? fixedSource()
                  : direction > 0
                  ? seed!.start
                  : seed!.end;
              final reads = reader.windows.reads.length;
              await reader.dwellUntilRead(tester, reads);
              // 扩窗后仍用同一按下指针继续移动，不能重放旧屏幕固定端。
              await gesture.moveBy(const Offset(0, 2));
              await tester.pumpAndSettle();
              expect(fixedSource(), fixed);
              final extended = sourceRange();
              if (direction > 0) {
                expect(extended.end, greaterThan(originalBand.end));
              } else {
                expect(extended.start, lessThan(originalBand.start));
              }
              await gesture.up();
              await tester.pumpAndSettle();
              final released = sourceRange();
              final finalReads = List<int>.of(reader.windows.reads);
              await tester.pump(const Duration(seconds: 2));
              await tester.pumpAndSettle();
              expect(reader.windows.reads, finalReads);
              expect(sourceRange().start, released.start);
              expect(sourceRange().end, released.end);
              if (mouse) await _showMouseSelectionMenu(tester);
              await _highlight(tester);
              expect(reader.annotation!.start, released.start);
              expect(reader.annotation!.end, released.end);
              expect(
                reader.index.textFor(reader.annotation!),
                reader.annotationQuote,
              );
              expect(reader.fullReads, 0);
              expect(tester.takeException(), isNull);
              await tester.pumpWidget(const SizedBox());
            },
            variant: mouse
                ? TargetPlatformVariant({
                    TargetPlatform.macOS,
                    TargetPlatform.windows,
                    TargetPlatform.linux,
                  })
                : platforms,
          );
        }
      }
    }
  }

  for (final rtl in [false, true]) {
    testWidgets(
      'reversed end handle keeps the original fixed source when prepending rtl=$rtl',
      (tester) async {
        final reader = _Reader(windowed: true, rtl: rtl);
        await reader.mountMiddle(tester);
        TextRange sourceRange() {
          final raw = _selection(tester).getSelection()!;
          return tester
              .widget<FlowTextSelection>(find.byType(FlowTextSelection))
              .resolveRange(
                raw.startOffset,
                raw.endOffset,
                _selection(tester).getSelectedContent()!.plainText,
              )!;
        }

        final fixed = sourceRange().start;
        final bounds = reader.viewport(tester);
        final gesture = await tester.startGesture(
          _handle(tester, start: false),
        );
        await gesture.moveTo(Offset(bounds.center.dx, bounds.top + 30));
        await tester.pump();
        await gesture.moveTo(
          Offset(rtl ? bounds.right - 5 : bounds.left + 5, bounds.top + 30),
        );
        await tester.pump();
        final reversed = _selection(tester).getSelection()!;
        expect(reversed.startOffset, greaterThan(reversed.endOffset));
        expect(sourceRange().end, fixed);
        final reads = reader.windows.reads.length;
        await reader.dwellUntilRead(tester, reads);
        await gesture.up();
        await tester.pumpAndSettle();
        final after = sourceRange();
        expect(after.end, fixed);
        expect(
          after.start,
          lessThan(reader.windows.chapterWindows(0)!.start(1)),
        );
        await _highlight(tester);
        expect(reader.annotation!.end, fixed);
        expect(
          reader.index.textFor(reader.annotation!),
          reader.annotationQuote,
        );
        expect(reader.fullReads, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );
  }

  for (final mode in [TextReadingMode.paged, TextReadingMode.scroll]) {
    testWidgets(
      'small appended window may fit the current page and still continue the next dwell mode=$mode',
      (tester) async {
        final reader = _Reader(windowed: true, windowTarget: 70, mode: mode);
        await reader.mount(tester);
        await reader.select(tester);
        final gesture = await reader.drag(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(reader.windows.reads, [0, 1, 2]);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(reader.windows.reads, [0, 1, 2, 3]);
        expect(reader.fullReads, 0);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );
  }

  for (final mode in [TextReadingMode.paged, TextReadingMode.scroll]) {
    for (final rtl in [false, true]) {
      for (final start in [false, true]) {
        testWidgets(
          'handle continues into an unloaded window without selecting the full chapter rtl=$rtl start=$start mode=$mode',
          (tester) async {
            final reader = _Reader(windowed: true, rtl: rtl, mode: mode);
            final middle = reader.windows.chapterWindows(0)!.start(2);
            reader.position = TextOffsetLocator(
              chapterIndex: 0,
              offset: 0,
              chapterId: reader.index.chapterKey,
              textRange: reader.index.range(middle, middle),
            );
            await reader.mount(tester);
            await reader.select(tester);
            final turnsToUnloaded = reader.pages!.pageCount;
            final beforeBand = tester
                .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
                .windowTextIndex!;
            TextRange range() {
              final raw = _selection(tester).getSelection()!;
              return tester
                  .widget<FlowTextSelection>(find.byType(FlowTextSelection))
                  .resolveRange(
                    raw.startOffset,
                    raw.endOffset,
                    _selection(tester).getSelectedContent()!.plainText,
                  )!;
            }

            final before = range();
            final reads = List<int>.of(reader.windows.reads);
            final gesture = await reader.drag(
              tester,
              start: start,
              direction: start ? -1 : 1,
            );
            // 同一指针逐页停留，读取首个相邻窗后即停止；估算整章页数是既有上界。
            for (
              var turn = 0;
              turn < turnsToUnloaded &&
                  reader.windows.reads.length == reads.length;
              turn++
            ) {
              await tester.pump(const Duration(milliseconds: 500));
              await tester.pumpAndSettle();
            }
            final afterBand = tester
                .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
                .windowTextIndex!;
            if (start) {
              expect(afterBand.start, lessThan(beforeBand.start));
              expect(reader.windows.reads.sublist(reads.length), [0]);
              expect(range().end, before.end);
              expect(range().start, lessThan(beforeBand.start));
            } else {
              expect(afterBand.end, greaterThan(beforeBand.end));
              expect(reader.windows.reads.sublist(reads.length), [4]);
              expect(range().start, before.start);
              expect(range().end, greaterThan(beforeBand.end));
            }
            expect(reader.fullReads, 0);
            await gesture.up();
            await tester.pumpAndSettle();
            final quote = FlowTextIndex.normalize(
              _selection(tester).getSelectedContent()!.plainText,
            );
            await _highlight(tester);
            expect(
              reader.index.validate(reader.annotation!),
              TextRangeStatus.resolved,
            );
            expect(
              reader.index.textFor(reader.annotation!),
              reader.annotationQuote,
            );
            expect(FlowTextIndex.normalize(reader.annotationQuote!), quote);
            expect(reader.fullReads, 0);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
          },
          variant: platforms,
        );
      }
    }
  }

  for (final pointer in ['handle', 'touch', 'mouse']) {
    for (final config in [
      (TextReadingMode.paged, false),
      (TextReadingMode.scroll, false),
      (TextReadingMode.paged, true),
    ]) {
      final (mode, doublePage) = config;
      for (final rtl in [false, true]) {
        for (final start in [false, true]) {
          for (final stop in ['up', 'cancel']) {
            testWidgets(
              'committed window restores the released source range $stop rtl=$rtl start=$start mode=$mode pointer=$pointer doublePage=$doublePage',
              (tester) async {
                final reader = _Reader(
                  windowed: true,
                  rtl: rtl,
                  mode: mode,
                  doublePage: doublePage,
                );
                if (doublePage) reader.viewSize = const Size(820, 600);
                await reader.mountMiddle(
                  tester,
                  selectText: pointer == 'handle',
                );
                final pending = Completer<FlowChapterWindow>();
                final target = start ? 0 : 4;
                reader.windows.onRead = (w) async => w == target
                    ? await pending.future
                    : reader.windows.pieces[w];
                final previousReads = reader.windows.reads.length;
                final gesture = pointer == 'handle'
                    ? await reader.drag(
                        tester,
                        start: start,
                        direction: start ? -1 : 1,
                      )
                    : (await reader.dragBody(
                        tester,
                        mouse: pointer == 'mouse',
                        direction: start ? -1 : 1,
                      )).gesture;
                await reader.dwellUntilRead(tester, previousReads);
                TextRange sourceRange() {
                  final raw = _selection(tester).getSelection()!;
                  return tester
                      .widget<FlowTextSelection>(find.byType(FlowTextSelection))
                      .resolveRange(
                        raw.startOffset,
                        raw.endOffset,
                        _selection(tester).getSelectedContent()!.plainText,
                      )!;
                }

                final beforeRelease = sourceRange();
                final readingSource = reader.observedPosition?.textRange?.start;
                expect(readingSource, isNotNull);
                Offset? readingPoint() => tester
                    .widget<FlowTextSelection>(find.byType(FlowTextSelection))
                    .selectionPosition!(readingSource!, true);
                final beforePoint = readingPoint();
                expect(beforePoint, isNotNull);
                pending.complete(reader.windows.pieces[target]);
                // 排空 I/O 的微任务，让正文提交但尚未绘制；松手不能回滚提交或丢失选区。
                await tester.idle();
                final snapshot = (_selection(
                  tester,
                ) as FlowSelectionSnapshot).retainedSourceRange;
                expect(snapshot?.chapterKey, beforeRelease.chapterKey);
                expect(snapshot?.revision, beforeRelease.revision);
                expect(snapshot?.start, beforeRelease.start);
                expect(snapshot?.end, beforeRelease.end);
                if (stop == 'up') {
                  await gesture.up();
                } else {
                  await gesture.cancel();
                }
                await tester.pumpAndSettle();
                expect(
                  (_selection(
                    tester,
                  ) as FlowSelectionSnapshot).retainedSourceRange,
                  isNull,
                );
                final mouseCancelled = pointer == 'mouse' && stop == 'cancel';
                final restored = mouseCancelled ? null : sourceRange();
                if (mouseCancelled) {
                  // SDK 鼠标识别器的 onCancel 显式清除选区，不能恢复已被用户取消的选择。
                  expect(
                    _selection(tester).getSelectedContent()?.plainText ?? '',
                    isEmpty,
                  );
                }
                // 全章估计页码会随正文带密度变化；核对实际字形坐标，
                // 末尾追加和滚动模式的前方补窗都不能移动已可见正文。
                if (restored != null) {
                  if (!start || mode == TextReadingMode.scroll) {
                    expect(readingPoint(), beforePoint);
                  }
                  expect(restored.start, beforeRelease.start);
                  expect(restored.end, beforeRelease.end);
                }
                expect(
                  reader.observedPosition?.textRange?.start,
                  readingSource,
                );
                final reads = List<int>.of(reader.windows.reads);
                final after = tester
                    .widget<FlowChapterRenderer>(
                      find.byType(FlowChapterRenderer),
                    )
                    .windowTextIndex!;
                await tester.pump(const Duration(seconds: 2));
                await tester.pumpAndSettle();
                expect(reader.windows.reads, reads);
                expect(
                  tester
                      .widget<FlowChapterRenderer>(
                        find.byType(FlowChapterRenderer),
                      )
                      .windowTextIndex!
                      .start,
                  after.start,
                );
                expect(
                  tester
                      .widget<FlowChapterRenderer>(
                        find.byType(FlowChapterRenderer),
                      )
                      .windowTextIndex!
                      .end,
                  after.end,
                );
                if (restored != null) {
                  expect(reader.index.textFor(restored), isNotNull);
                }
                expect(reader.fullReads, 0);
                expect(tester.takeException(), isNull);
                await tester.pumpWidget(const SizedBox());
              },
              variant: pointer == 'mouse'
                  ? TargetPlatformVariant.only(TargetPlatform.macOS)
                  : platforms,
            );
          }
        }
      }
    }
  }

  for (final config in [
    (TextReadingMode.paged, false),
    (TextReadingMode.scroll, false),
    (TextReadingMode.paged, true),
  ]) {
    final (mode, doublePage) = config;
    for (final pointer in ['handle', 'touch', 'mouse']) {
      for (final rtl in [false, true]) {
        for (final stop in [
          'up',
          'cancel',
          'leave',
          'clear',
          'navigation',
          'unmount',
          'second pointer',
          'font',
        ]) {
          testWidgets(
            'pending window read stops on $stop rtl=$rtl pointer=$pointer mode=$mode doublePage=$doublePage',
            (tester) async {
              final reader = _Reader(
                windowed: true,
                rtl: rtl,
                mode: mode,
                doublePage: doublePage,
              );
              if (doublePage) reader.viewSize = const Size(820, 600);
              await reader.mountMiddle(tester, selectText: pointer == 'handle');
              final before = tester
                  .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
                  .windowTextIndex!;
              final pending = Completer<FlowChapterWindow>();
              reader.windows.onRead = (w) async =>
                  w == 4 ? await pending.future : reader.windows.pieces[w];
              final previousReads = reader.windows.reads.length;
              final gesture = pointer == 'handle'
                  ? await reader.drag(tester)
                  : (await reader.dragBody(
                      tester,
                      mouse: pointer == 'mouse',
                    )).gesture;
              await reader.dwellUntilRead(tester, previousReads);
              TestGesture? second;
              switch (stop) {
                case 'up':
                  await gesture.up();
                case 'cancel':
                  await gesture.cancel();
                case 'leave':
                  await gesture.moveTo(reader.viewport(tester).center);
                case 'clear':
                  tester
                      .state<SelectionAreaState>(find.byType(SelectionArea))
                      .selectableRegion
                      .clearSelection();
                case 'navigation':
                  reader.position = TextOffsetLocator(
                    chapterIndex: 0,
                    offset: 0,
                    chapterId: reader.index.chapterKey,
                    textRange: reader.index.range(0, 0),
                  );
                  reader.revision++;
                  await tester.pumpWidget(reader.app());
                case 'unmount':
                  await tester.pumpWidget(const SizedBox());
                case 'second pointer':
                  second = await tester.startGesture(
                    const Offset(5, 5),
                    pointer: 99,
                  );
                case 'font':
                  reader.fontSize = 20;
                  await tester.pumpWidget(reader.app());
              }
              await tester.pumpAndSettle();
              final stoppedQuote = stop == 'unmount'
                  ? null
                  : _selection(tester).getSelectedContent()?.plainText ?? '';
              pending.complete(reader.windows.pieces[4]);
              await tester.pumpAndSettle();
              if (stop != 'unmount') {
                // 额外触摸可由 SDK 清空选择；晚到读取必须保留停止后的真实结果。
                expect(
                  _selection(tester).getSelectedContent()?.plainText ?? '',
                  stoppedQuote,
                );
                final after = tester
                    .widget<FlowChapterRenderer>(
                      find.byType(FlowChapterRenderer),
                    )
                    .windowTextIndex!;
                final windows = reader.windows.chapterWindows(0)!;
                expect(
                  windows.windowAt(after.end - 1) -
                      windows.windowAt(after.start) +
                      1,
                  lessThanOrEqualTo(3),
                );
                if ([
                      'up',
                      'cancel',
                      'leave',
                      'second pointer',
                    ].contains(stop) &&
                    !(pointer == 'mouse' && stop == 'cancel')) {
                  expect(after.start, before.start);
                  expect(after.end, before.end);
                  if (stop != 'second pointer') {
                    expect(
                      _selection(tester).getSelectedContent()!.plainText,
                      isNotEmpty,
                    );
                  }
                }
                if (stop == 'clear' ||
                    stop == 'navigation' ||
                    (pointer == 'mouse' && stop == 'cancel')) {
                  expect(
                    _selection(tester).getSelectedContent()?.plainText ?? '',
                    isEmpty,
                  );
                }
              }
              await second?.cancel();
              if (!['up', 'cancel'].contains(stop)) await gesture.up();
              await tester.pumpAndSettle();
              expect(reader.fullReads, 0);
              expect(tester.takeException(), isNull);
              await tester.pumpWidget(const SizedBox());
            },
            variant: pointer == 'mouse'
                ? TargetPlatformVariant.only(TargetPlatform.macOS)
                : platforms,
          );
        }
      }
    }
  }

  testWidgets(
    'cancelled boundary read does not block annotating the retained source range',
    (tester) async {
      final reader = _Reader(windowed: true);
      await reader.mountMiddle(tester);
      final pending = Completer<FlowChapterWindow>();
      reader.windows.onRead = (w) async =>
          w == 4 ? await pending.future : reader.windows.pieces[w];
      final reads = reader.windows.reads.length;
      final gesture = await reader.drag(tester);
      await reader.dwellUntilRead(tester, reads);
      await gesture.up();
      await tester.pumpAndSettle();
      final quote = FlowTextIndex.normalize(
        _selection(tester).getSelectedContent()!.plainText,
      );
      await _highlight(tester);
      expect(reader.annotation, isNotNull);
      expect(reader.index.textFor(reader.annotation!), reader.annotationQuote);
      expect(FlowTextIndex.normalize(reader.annotationQuote!), quote);
      pending.complete(reader.windows.pieces[4]);
      await tester.pumpAndSettle();
      expect(reader.fullReads, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    variant: platforms,
  );

  testWidgets(
    'leaving and reentering while a cancelled read drains starts a fresh dwell',
    (tester) async {
      final reader = _Reader(windowed: true);
      await reader.mountMiddle(tester);
      final pending = Completer<FlowChapterWindow>();
      var first = true;
      reader.windows.onRead = (w) async {
        if (w == 4 && first) {
          first = false;
          return await pending.future;
        }
        return reader.windows.pieces[w];
      };
      final reads = reader.windows.reads.length;
      final gesture = await reader.drag(tester);
      await reader.dwellUntilRead(tester, reads);
      final before = tester
          .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
          .windowTextIndex!;
      final bounds = reader.viewport(tester);
      await gesture.moveTo(bounds.center);
      await tester.pump();
      await gesture.moveTo(Offset(bounds.right - 5, bounds.center.dy));
      await tester.pump();
      pending.complete(reader.windows.pieces[4]);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .windowTextIndex!
            .end,
        before.end,
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(reader.windows.reads.where((w) => w == 4), hasLength(2));
      expect(
        tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .windowTextIndex!
            .end,
        greaterThan(before.end),
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(reader.fullReads, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    variant: platforms,
  );

  for (final pointer in ['handle', 'touch', 'mouse']) {
    for (final rtl in [false, true]) {
      testWidgets(
        'failed window gesture keeps its range and retries after leaving the edge rtl=$rtl pointer=$pointer',
        (tester) async {
          final reader = _Reader(windowed: true, rtl: rtl);
          await reader.mountMiddle(tester, selectText: pointer == 'handle');
          final before = tester
              .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
              .windowTextIndex!;
          reader.windows.onRead = (w) async => w == 4
              ? throw StateError('Selection window unavailable')
              : reader.windows.pieces[w];
          final previousReads = reader.windows.reads.length;
          final gesture = pointer == 'handle'
              ? await reader.drag(tester)
              : (await reader.dragBody(
                  tester,
                  mouse: pointer == 'mouse',
                )).gesture;
          await reader.dwellUntilRead(tester, previousReads);
          expect(
            tester
                .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
                .windowTextIndex!
                .end,
            before.end,
          );
          expect(
            _selection(tester).getSelectedContent()!.plainText,
            isNotEmpty,
          );
          expect(
            find.textContaining('Selection window unavailable'),
            findsOneWidget,
          );
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();
          expect(reader.windows.reads.where((w) => w == 4), hasLength(1));
          reader.windows.onRead = null;
          await gesture.moveTo(reader.viewport(tester).center);
          await tester.pump();
          final bounds = reader.viewport(tester);
          await gesture.moveTo(
            Offset(rtl ? bounds.left + 5 : bounds.right - 5, bounds.center.dy),
          );
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pumpAndSettle();
          expect(reader.windows.reads.where((w) => w == 4), hasLength(2));
          expect(
            tester
                .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
                .windowTextIndex!
                .end,
            greaterThan(before.end),
          );
          await gesture.up();
          await tester.pumpAndSettle();
          final quote = FlowTextIndex.normalize(
            _selection(tester).getSelectedContent()!.plainText,
          );
          if (pointer == 'mouse') await _showMouseSelectionMenu(tester);
          await _highlight(tester);
          expect(FlowTextIndex.normalize(reader.annotationQuote!), quote);
          expect(
            reader.index.textFor(reader.annotation!),
            reader.annotationQuote,
          );
          expect(reader.fullReads, 0);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
        variant: pointer == 'mouse'
            ? TargetPlatformVariant.only(TargetPlatform.macOS)
            : platforms,
      );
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

  testWidgets(
    'double-page collapsed SDK endpoints keep the narrow handle active',
    (tester) async {
      final reader = _NativeSpreadReader(rtl: true)
        ..viewSize = const Size(411.428571, 866.285714);
      await reader.mount(tester);
      await reader.select(tester);
      final initial = _sourceRange(tester);
      final oldEnd = tester
          .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
          .windowTextIndex!
          .end;
      final reads = reader.windows.reads.length;
      final from = _handle(tester, start: false);
      final to = reader.bodyEdge(tester, 1);
      final gesture = await tester.startGesture(from);
      await gesture.moveBy(const Offset(-30, -10));
      await tester.pump();
      final spread = tester
          .widgetList<SelectionContainer>(find.byType(SelectionContainer))
          .map((w) => w.delegate)
          .whereType<FlowSpreadSelectionDelegate>()
          .single;
      final page = spread.pageDelegate(false);
      final collapsedPoint = tester
          .widget<FlowTextSelection>(find.byType(FlowTextSelection))
          .selectionPosition!(initial.start, true)!;
      // 模拟嵌套 SDK 委托在同一次端点移动中短暂提交相等原始端点。
      // 不替换选择规则；真正的指针继续在下方完成扩窗。
      page.dispatchSelectionEvent(
        SelectionEdgeUpdateEvent.forStart(globalPosition: collapsedPoint),
      );
      page.dispatchSelectionEvent(
        SelectionEdgeUpdateEvent.forEnd(globalPosition: collapsedPoint),
      );
      await tester.pump();
      final collapsed = _selection(tester).getSelection()!;
      expect(collapsed.startOffset, collapsed.endOffset);
      expect(_selection(tester).value.status, SelectionStatus.uncollapsed);
      for (var i = 1; i <= 10; i++) {
        await gesture.moveTo(Offset.lerp(from, to, i / 10)!);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await reader.dwellUntilRead(tester, reads);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      final range = _sourceRange(tester);
      expect(range.start, initial.start);
      expect(range.end, greaterThan(oldEnd));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  for (final rtl in [false, true]) {
    testWidgets(
      'double-page endpoint belongs to the painted short-page clip rtl=$rtl',
      (tester) async {
        final reader = _ShortPageSpreadReader(rtl: rtl)
          ..viewSize = const Size(411.428571, 866.285714);
        await reader.mount(tester);
        final projection = tester
            .widgetList<SelectionContainer>(find.byType(SelectionContainer))
            .map((w) => w.delegate)
            .whereType<FlowSpreadSelectionDelegate>()
            .single;
        final secondBounds = projection.pageBounds(true)!;
        Offset? target;
        var top = double.infinity;
        final root = tester.renderObject<RenderBox>(
          find.byType(FlowContentViewport),
        );
        for (final paragraph in tester.renderObjectList<RenderParagraph>(
          find.byType(RichText),
        )) {
          final text = paragraph.text.toPlainText();
          for (final match in RegExp(
            rtl ? 'القراءة' : 'Reading',
          ).allMatches(text)) {
            for (final box in paragraph.getBoxesForSelection(
              TextSelection(baseOffset: match.start, extentOffset: match.end),
            )) {
              final point = paragraph.localToGlobal(box.toRect().center);
              if (!secondBounds.contains(point) || point.dy >= top) continue;
              final hits = BoxHitTestResult();
              root.hitTest(hits, position: root.globalToLocal(point));
              if (!hits.path.any((e) => identical(e.target, paragraph))) {
                continue;
              }
              top = point.dy;
              target = point;
            }
          }
        }
        expect(target, isNotNull);
        await tester.longPressAt(target!);
        await tester.pumpAndSettle();
        final delegate = _selection(tester);
        for (final point in [
          delegate.value.startSelectionPoint!,
          delegate.value.endSelectionPoint!,
        ]) {
          final glyph = MatrixUtils.transformPoint(
            delegate.getTransformTo(null),
            point.localPosition +
                Offset(
                  point.handleType == TextSelectionHandleType.right ? -.1 : .1,
                  -point.lineHeight / 2,
                ),
          );
          final hits = BoxHitTestResult();
          final viewport = tester.renderObject<RenderBox>(
            find.byType(FlowContentViewport),
          );
          viewport.hitTest(hits, position: viewport.globalToLocal(glyph));
          expect(
            hits.path.any((e) => e.target is RenderParagraph),
            isTrue,
            reason: '手柄必须落在已绘制文字旁，不能选择被另一页裁掉的副本',
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );
  }

  for (final legacy in [false, true]) {
    for (final mouse in [false, true]) {
      for (final rtl in [false, true]) {
        for (final reverse in [false, true]) {
          testWidgets(
            'double-page continuous body selection crosses the gutter rtl=$rtl reverse=$reverse mouse=$mouse legacy=$legacy',
            (tester) async {
              final reader = _Reader(doublePage: true, rtl: rtl, legacy: legacy)
                ..viewSize = const Size(820, 600);
              await reader.mount(tester);
              final viewport = tester.getRect(find.byType(FlowContentViewport));
              ({Offset point, int start, int end, int caret}) wordInPage(
                bool second,
              ) {
                final right = second != rtl;
                final bounds = Rect.fromLTWH(
                  right ? viewport.center.dx : viewport.left,
                  viewport.top,
                  viewport.width / 2,
                  viewport.height,
                ).deflate(24);
                ({Offset point, int start, int end, int caret})? best;
                var distance = double.infinity;
                final word = rtl ? 'القراءة' : 'Reading';
                for (final paragraph
                    in tester.renderObjectList<RenderParagraph>(
                      find.byType(RichText),
                    )) {
                  final text = paragraph.text.toPlainText();
                  final from = reader.index.text.indexOf(
                    FlowTextIndex.normalize(text),
                  );
                  if (from < 0) continue;
                  for (final match in RegExp(word).allMatches(text)) {
                    for (final box in paragraph.getBoxesForSelection(
                      TextSelection(
                        baseOffset: match.start,
                        extentOffset: match.end,
                      ),
                    )) {
                      final point = paragraph.localToGlobal(
                        box.toRect().center,
                      );
                      final delta = (point - bounds.center).distanceSquared;
                      if (!bounds.contains(point) || delta >= distance) {
                        continue;
                      }
                      if (!tester
                          .hitTestOnBinding(point)
                          .path
                          .any((e) => identical(e.target, paragraph))) {
                        continue;
                      }
                      distance = delta;
                      best = (
                        point: point,
                        caret:
                            from +
                            FlowTextIndex.normalizedOffset(
                              text,
                              paragraph
                                  .getPositionForOffset(
                                    paragraph.globalToLocal(point),
                                  )
                                  .offset,
                            ),
                        start:
                            from +
                            FlowTextIndex.normalizedOffset(text, match.start),
                        end:
                            from +
                            FlowTextIndex.normalizedOffset(text, match.end),
                      );
                    }
                  }
                }
                expect(best, isNotNull);
                return best!;
              }

              final first = wordInPage(false);
              final second = wordInPage(true);
              expect(second.start, greaterThan(first.end));
              final seed = reverse ? second : first;
              final target = reverse ? first : second;
              final gesture = await tester.startGesture(
                seed.point,
                kind: mouse ? PointerDeviceKind.mouse : PointerDeviceKind.touch,
              );
              await tester.pump(const Duration(milliseconds: 600));
              await gesture.moveTo(target.point);
              await tester.pump();
              await gesture.up();
              await tester.pumpAndSettle();
              if (mouse) await _showMouseSelectionMenu(tester);
              await _highlight(tester);
              expect(
                reader.annotation?.start,
                mouse ? first.caret : first.start,
              );
              expect(reader.annotation?.end, mouse ? second.caret : second.end);
              expect(reader.pages!.pageIndex, 0);
              expect(reader.chapterTurns, 0);
              expect(tester.takeException(), isNull);
              await tester.pumpWidget(const SizedBox());
            },
            variant: mouse
                ? TargetPlatformVariant({
                    TargetPlatform.macOS,
                    TargetPlatform.windows,
                    TargetPlatform.linux,
                  })
                : platforms,
          );
        }
      }
    }
  }

  for (final rtl in [false, true]) {
    testWidgets(
      'double-page mode switch keeps a cleared selection empty rtl=$rtl',
      (tester) async {
        var reader = _Reader(doublePage: true, rtl: rtl)
          ..viewSize = const Size(820, 600);
        await reader.mount(tester);
        await reader.select(tester);
        expect(_selection(tester).getSelectedContent(), isNotNull);
        for (final doublePage in [false, true]) {
          _selection(tester)
              .dispatchSelectionEvent(const ClearSelectionEvent());
          await tester.pumpAndSettle();
          reader = _Reader(doublePage: doublePage, rtl: rtl)
            ..viewSize = const Size(820, 600);
          await reader.mount(tester);
          expect(_selection(tester).getSelectedContent(), isNull);
          await reader.select(tester);
          expect(
            _selection(tester).getSelectedContent()!.plainText,
            rtl ? 'القراءة' : 'Reading',
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );

    testWidgets(
      'double-page select all includes the source exactly once rtl=$rtl',
      (tester) async {
        final reader = _Reader(doublePage: true, rtl: rtl)
          ..viewSize = const Size(820, 600);
        await reader.mount(tester);
        await reader.select(tester);
        _selection(tester)
            .dispatchSelectionEvent(const SelectAllSelectionEvent());
        await tester.pumpAndSettle();
        expect(
          FlowTextIndex.normalize(
            _selection(tester).getSelectedContent()!.plainText,
          ),
          reader.index.text,
        );
        final range = _sourceRange(tester);
        expect(range.start, 0);
        expect(range.end, reader.index.text.length);
        expect(_selection(tester).value.selectionRects, isNotEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );
  }

  for (final mouse in [false, true]) {
    for (final rtl in [false, true]) {
      for (final direction in [-1, 1]) {
        testWidgets(
          'double-page body pointer expands unloaded windows mouse=$mouse rtl=$rtl direction=$direction',
          (tester) async {
            final reader = _Reader(windowed: true, doublePage: true, rtl: rtl)
              ..viewSize = const Size(820, 600);
            await reader.mountMiddle(tester, selectText: false);
            final band = tester
                .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
                .windowTextIndex!;
            final drag = await reader.dragBody(
              tester,
              mouse: mouse,
              direction: direction,
            );
            final reads = reader.windows.reads.length;
            final raw = _selection(tester).getSelection()!;
            final seedRange = _sourceRange(tester);
            final fixed = mouse
                ? (raw.startOffset <= raw.endOffset
                      ? seedRange.start
                      : seedRange.end)
                : direction > 0
                ? drag.seed!.start
                : drag.seed!.end;
            await reader.dwellUntilRead(tester, reads);
            final selected = _sourceRange(tester);
            final selectedRaw = _selection(tester).getSelection()!;
            expect(
              selectedRaw.startOffset <= selectedRaw.endOffset
                  ? selected.start
                  : selected.end,
              fixed,
            );
            expect(
              direction > 0 ? selected.end : selected.start,
              direction > 0 ? greaterThan(band.end) : lessThan(band.start),
            );
            await drag.gesture.up();
            await tester.pumpAndSettle();
            final released = _sourceRange(tester);
            final finalReads = List<int>.of(reader.windows.reads);
            await tester.pump(const Duration(seconds: 2));
            await tester.pumpAndSettle();
            expect(reader.windows.reads, finalReads);
            expect(_sourceRange(tester).start, released.start);
            expect(_sourceRange(tester).end, released.end);
            if (mouse) await _showMouseSelectionMenu(tester);
            await _highlight(tester);
            expect(reader.annotation?.start, released.start);
            expect(reader.annotation?.end, released.end);
            expect(
              reader.index.textFor(reader.annotation!),
              reader.annotationQuote,
            );
            expect(reader.fullReads, 0);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
          },
          variant: mouse ? TargetPlatformVariant.desktop() : platforms,
        );
      }
    }
  }

  for (final rtl in [false, true]) {
    for (final start in [false, true]) {
      testWidgets(
        'double-page handle dwell turns one spread rtl=$rtl start=$start',
        (tester) async {
          final reader = _Reader(doublePage: true, rtl: rtl)
            ..viewSize = const Size(820, 600);
          final middle = reader.index.text.length * (start ? 3 : 1) ~/ 4;
          reader.position = TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            chapterId: reader.index.chapterKey,
            textRange: reader.index.range(middle, middle),
          );
          await reader.mount(tester);
          await reader.select(tester);
          final seed = _sourceRange(tester);
          final before = reader.pages!.pageIndex;
          expect(
            start ? before >= 2 : before + 2 < reader.pages!.pageCount,
            isTrue,
          );
          final gesture = await reader.drag(
            tester,
            start: start,
            direction: start ? -1 : 1,
          );
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pumpAndSettle();
          expect(reader.pages!.pageIndex, before + (start ? -2 : 2));
          final range = _sourceRange(tester);
          expect(
            start ? range.end : range.start,
            start ? seed.end : seed.start,
          );
          expect(
            start ? range.start : range.end,
            start ? lessThan(seed.start) : greaterThan(seed.end),
          );
          expect(
            FlowTextIndex.normalize(
              _selection(tester).getSelectedContent()!.plainText,
            ),
            FlowTextIndex.normalize(reader.index.textFor(range)!),
          );
          await gesture.up();
          await tester.pumpAndSettle();
          final releasedPage = reader.pages!.pageIndex;
          final released = _sourceRange(tester);
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();
          expect(reader.pages!.pageIndex, releasedPage);
          expect(_sourceRange(tester).start, released.start);
          expect(_sourceRange(tester).end, released.end);
          await _highlight(tester);
          expect(reader.annotation?.start, released.start);
          expect(reader.annotation?.end, released.end);
          expect(reader.chapterTurns, 0);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
        variant: platforms,
      );
    }
  }

  for (final rtl in [false, true]) {
    for (final start in [false, true]) {
      testWidgets(
        'double-page selection extends into an unloaded window rtl=$rtl start=$start',
        (tester) async {
          final reader = _Reader(windowed: true, doublePage: true, rtl: rtl)
            ..viewSize = const Size(820, 600);
          await reader.mountMiddle(tester);
          final band = tester
              .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
              .windowTextIndex!;
          final seed = _sourceRange(tester);
          final reads = reader.windows.reads.length;
          final gesture = await reader.drag(
            tester,
            start: start,
            direction: start ? -1 : 1,
          );
          await reader.dwellUntilRead(tester, reads);
          final range = _sourceRange(tester);
          expect(
            start ? range.end : range.start,
            start ? seed.end : seed.start,
          );
          expect(
            start ? range.start : range.end,
            start ? lessThan(band.start) : greaterThan(band.end),
          );
          expect(reader.windows.reads.sublist(reads), [start ? 0 : 4]);
          expect(reader.fullReads, 0);
          await gesture.up();
          await tester.pumpAndSettle();
          final released = _sourceRange(tester);
          final finalReads = List<int>.of(reader.windows.reads);
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();
          expect(reader.windows.reads, finalReads);
          expect(_sourceRange(tester).start, released.start);
          expect(_sourceRange(tester).end, released.end);
          await _highlight(tester);
          expect(reader.annotation?.start, released.start);
          expect(reader.annotation?.end, released.end);
          expect(
            reader.index.textFor(reader.annotation!),
            reader.annotationQuote,
          );
          expect(reader.fullReads, 0);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
        variant: platforms,
      );
    }
  }

  for (final rtl in [false, true]) {
    testWidgets(
      'double-page window select all loads the full source once rtl=$rtl',
      (tester) async {
        final reader = _Reader(windowed: true, doublePage: true, rtl: rtl)
          ..viewSize = const Size(820, 600);
        await reader.mountMiddle(tester);
        expect(reader.fullReads, 0);
        Actions.invoke(
          tester.element(find.byType(SelectionArea)),
          const SelectAllTextIntent(SelectionChangedCause.keyboard),
        );
        await tester.pumpAndSettle();
        expect(reader.fullReads, 1);
        expect(
          FlowTextIndex.normalize(
            _selection(tester).getSelectedContent()!.plainText,
          ),
          reader.index.text,
        );
        final range = _sourceRange(tester);
        expect(range.start, 0);
        expect(range.end, reader.index.text.length);
        expect(range.chapterKey, reader.index.chapterKey);
        expect(range.revision, reader.index.revision);
        expect(_selection(tester).value.selectionRects, isNotEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );
  }

  for (final config in [
    (TextReadingMode.scroll, false),
    (TextReadingMode.paged, true),
  ]) {
    testWidgets(
      'scroll without windows and double-page gutter do not auto-turn $config',
      (tester) async {
        final reader = _Reader(mode: config.$1, doublePage: config.$2);
        await reader.mount(tester);
        await reader.select(tester);
        final before = reader.pages!.pageIndex;
        final gesture = await reader.drag(tester);
        if (config.$2) {
          await gesture.moveTo(
            tester.getRect(find.byType(FlowContentViewport)).center,
          );
          await tester.pump();
        }
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(reader.pages!.pageIndex, before);
        expect(reader.chapterTurns, 0);
        await gesture.up();
        await tester.pumpWidget(const SizedBox());
      },
      variant: platforms,
    );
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
