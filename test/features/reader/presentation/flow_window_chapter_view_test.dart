import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'
    show cupertinoTextSelectionHandleControls;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class _Windows implements FlowChapterWindowReader {
  _Windows(this.content, {int target = 6000})
    : pieces = partitionFlowChapter(content, targetCharacters: target);
  final FlowChapter content;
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

void main() {
  FlowChapter chapter() {
    final blocks = [
      for (var i = 0; i < 30; i++)
        FlowBlock.text([
          FlowInline(text: 'Paragraph $i. ${'Read this text 中文. ' * 250}'),
        ]),
    ];
    return FlowChapter(
      index: 0,
      title: 'Long chapter',
      sourceKey: 'old:0',
      blocks: blocks,
      text: flowBlocksText(blocks),
    );
  }

  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1280, 900),
  ]) {
    testWidgets('window scroll and canonical reopen $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final original = chapter();
      final reader = _Windows(original);
      final windows = reader.chapterWindows(0)!;
      TextOffsetLocator? saved;
      FlowPagination? pagination;
      var fullReads = 0;
      Widget app(TextOffsetLocator position, {Key? key}) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlowWindowChapterView(
            key: key,
            reader: reader,
            windows: windows,
            loadChapter: () async {
              fullReads++;
              return original;
            },
            initialPosition: position,
            preferences: const TextReadingPreferences(
              mode: TextReadingMode.scroll,
            ),
            onPositionChanged: (value) => saved = value,
            onChapterSelected: (_) {},
            onPaginationChanged: (value) => pagination = value,
          ),
        ),
      );
      final initial = TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        chapterId: 'old:0',
        textRange: FlowTextIndex(original)
            .range(windows.start(5), windows.start(5)),
      );
      await tester.pumpWidget(app(initial));
      await tester.pumpAndSettle();
      expect(fullReads, 0);
      expect(reader.reads.toSet(), {4, 5, 6});
      final before = saved!.textRange!.start;
      await tester.drag(
        find.byKey(const Key('flow-content-scroll')),
        const Offset(0, -550),
      );
      await tester.pumpAndSettle();
      expect(saved!.textRange!.start, greaterThan(before));
      expect(saved!.textRange!.revision, FlowTextIndex(original).revision);
      expect(pagination!.isEstimated, isTrue);
      expect(pagination!.progression, lessThan(.5));
      final locator = saved!;
      final loaded = tester.widget<FlowChapterRenderer>(
        find.byType(FlowChapterRenderer),
      );
      expect(loaded.chapter.text.length, lessThan(original.text.length ~/ 3));
      expect(fullReads, 0);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(locator, key: const ValueKey('new process')));
      await tester.pumpAndSettle();
      expect(saved!.textRange!.start, locator.textRange!.start);
      expect(saved!.textRange!.revision, locator.textRange!.revision);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'real touch selection crossing storage windows produces one global annotation',
    (tester) async {
      final blocks = [
        for (var i = 0; i < 6; i++)
          FlowBlock.text([
            FlowInline(text: 'Window $i. Ordinary repeated paragraph text.'),
          ]),
      ];
      final original = FlowChapter(
        index: 0,
        title: 'Windows',
        sourceKey: 'old:0',
        text: flowBlocksText(blocks),
        blocks: blocks,
      );
      final reader = _Windows(original, target: 40);
      final windows = reader.chapterWindows(0)!;
      TextOffsetLocator? selected;
      String? quote;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FlowWindowChapterView(
              reader: reader,
              windows: windows,
              loadChapter: () async => original,
              initialPosition: TextOffsetLocator(
                chapterIndex: 0,
                offset: 0,
                textRange: FlowTextIndex(original)
                    .range(windows.start(1), windows.start(1)),
              ),
              preferences: const TextReadingPreferences(
                mode: TextReadingMode.scroll,
              ),
              onPositionChanged: (_) {},
              onChapterSelected: (_) {},
              onPaginationChanged: (_) {},
              onAnnotate: (locator, text, _) async {
                selected = locator;
                quote = text;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      RenderParagraph paragraph(int i) => tester.renderObject<RenderParagraph>(
        find
            .byWidgetPredicate(
              (w) =>
                  w is RichText && w.text.toPlainText().contains('Window $i.'),
            )
            .last,
      );
      Offset caret(RenderParagraph paragraph, int offset) =>
          paragraph.localToGlobal(
            paragraph.getOffsetForCaret(
                  TextPosition(offset: offset),
                  Rect.zero,
                ) +
                const Offset(1, 8),
          );
      final first = paragraph(1);
      final last = paragraph(2);
      final gesture = await tester.startGesture(
        caret(first, 22),
        kind: PointerDeviceKind.touch,
      );
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveTo(caret(first, 26));
      await tester.pump();
      await gesture.moveTo(caret(last, 17));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Highlight'));
      await tester.pumpAndSettle();
      final range = selected!.textRange!;
      expect(range.start, lessThan(windows.ends[1]));
      expect(range.end, greaterThan(windows.ends[1]));
      expect(FlowTextIndex(original).validate(range), TextRangeStatus.resolved);
      expect(quote, FlowTextIndex(original).textFor(range));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'whole selection adjusts an end handle beyond the initial window band and restores globally',
    (tester) async {
      final original = chapter();
      final full = FlowTextIndex(original);
      final reader = _Windows(original);
      final windows = reader.chapterWindows(0)!;
      TextOffsetLocator? annotation;
      String? quote;
      TextOffsetLocator? saved;
      var fullReads = 0;
      Widget app(TextOffsetLocator initial, {Key? key}) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlowWindowChapterView(
            key: key,
            reader: reader,
            windows: windows,
            loadChapter: () async {
              fullReads++;
              return original;
            },
            initialPosition: initial,
            preferences: const TextReadingPreferences(
              mode: TextReadingMode.scroll,
            ),
            onPositionChanged: (value) => saved = value,
            onChapterSelected: (_) {},
            onPaginationChanged: (_) {},
            onAnnotate: (locator, value, _) async {
              annotation = locator;
              quote = value;
            },
          ),
        ),
      );
      await tester.pumpWidget(
        app(const TextOffsetLocator(chapterIndex: 0, offset: 0)),
      );
      await tester.pumpAndSettle();
      final initialLength = tester
          .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
          .windowTextIndex!
          .text
          .length;
      expect(initialLength, lessThan(full.text.length ~/ 3));
      final paragraph = tester.renderObject<RenderParagraph>(
        find
            .byWidgetPredicate(
              (w) =>
                  w is RichText &&
                  w.text.toPlainText().startsWith('Paragraph 0.'),
            )
            .last,
      );
      final box = paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 14, extentOffset: 18),
          )
          .first;
      await tester.longPressAt(paragraph.localToGlobal(box.toRect().center));
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .byWidgetPredicate(
              (w) => w is Text && (w.data ?? '').toLowerCase() == 'select all',
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(fullReads, 1);
      StaticSelectionContainerDelegate selection() =>
          tester
                  .widget<SelectionContainer>(
                    find.byWidgetPredicate(
                      (w) => w is SelectionContainer && w.child is Listener,
                    ),
                  )
                  .delegate!
              as StaticSelectionContainerDelegate;
      var delegate = selection();
      final allText = FlowTextIndex.normalize(
        delegate.getSelectedContent()!.plainText,
      );
      expect(
        allText == full.text,
        isTrue,
        reason:
            'Full selection expected ${full.text.length} canonical units, got ${allText.length}',
      );
      final before = delegate.getSelection()!;
      expect(before.startOffset, 0);
      final scroll = tester
          .stateList<ScrollableState>(find.byType(Scrollable))
          .singleWhere(
            (s) =>
                s.position.axis == Axis.vertical &&
                s.context
                        .findAncestorWidgetOfExactType<SingleChildScrollView>()
                        ?.key ==
                    const Key('flow-content-scroll'),
          );
      // 仅定位到可见章尾以操作实际手柄，不把程序跳转当作原生滚动验收。
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      delegate = selection();
      final point = delegate.value.endSelectionPoint!;
      final platform = Theme.of(
        tester.element(find.byType(FlowChapterRenderer)),
      ).platform;
      final controls = platform == TargetPlatform.iOS
          ? cupertinoTextSelectionHandleControls
          : materialTextSelectionHandleControls;
      final global = MatrixUtils.transformPoint(
        delegate.getTransformTo(null),
        point.localPosition,
      );
      final handleSize = controls.getHandleSize(point.lineHeight);
      final origin =
          global -
          controls.getHandleAnchor(
            TextSelectionHandleType.right,
            point.lineHeight,
          );
      // Android 章尾手柄的中心可能越出屏幕，只注入仍可见的手柄部分。
      final viewport =
          Offset.zero &
          (tester.view.physicalSize / tester.view.devicePixelRatio);
      final visible = (origin & handleSize).intersect(viewport);
      expect(visible.isEmpty, isFalse);
      final center = visible.center;
      expect(tester.hitTestOnBinding(center).path.length, greaterThan(2));
      final gesture = await tester.startGesture(center);
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -140));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      final after = selection().getSelection()!;
      expect(after.startOffset, before.startOffset);
      expect(after.endOffset, lessThan(before.endOffset));
      final selected = FlowTextIndex.normalize(
        selection().getSelectedContent()!.plainText,
      );
      expect(selected.length, greaterThan(initialLength * 3));
      await tester.tap(find.text('Highlight'));
      await tester.pumpAndSettle();
      final range = annotation!.textRange!;
      expect(range.start, 0);
      expect(range.end, selected.length);
      expect(full.validate(range), TextRangeStatus.resolved);
      expect(
        quote == full.textFor(range),
        isTrue,
        reason: 'Annotation quote preserves the exact source span',
      );
      final restore = TextOffsetLocator(
        chapterIndex: 0,
        chapterId: full.chapterKey,
        offset: 0,
        textRange: full.range(range.end, range.end),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        app(restore, key: const ValueKey('restored selection endpoint')),
      );
      await tester.pumpAndSettle();
      expect(saved!.textRange!.start, range.end);
      expect(saved!.textRange!.revision, full.revision);
      expect(fullReads, 1);
      expect(
        tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .chapter
            .text
            .length,
        lessThan(original.text.length ~/ 3),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'offscreen preview releases the previous selection freeze and reads the true chapter end',
    (tester) async {
      final original = chapter();
      final reader = _Windows(original);
      final windows = reader.chapterWindows(0)!;
      final controller = FlowPageSnapshotController();
      var preview = false;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return FlowWindowChapterView(
                  reader: reader,
                  windows: windows,
                  loadChapter: () async => original,
                  initialPosition: const TextOffsetLocator(
                    chapterIndex: 0,
                    offset: 0,
                  ),
                  snapshotController: controller,
                  previewOnly: preview,
                  preferences: const TextReadingPreferences(),
                  onPositionChanged: (_) {},
                  onChapterSelected: (_) {},
                  onPaginationChanged: (_) {},
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      tester
          .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
          .onSelectionChanged!(true);
      update(() => preview = true);
      await tester.pumpAndSettle();
      final prepare = controller.prepareBoundary!(true);
      await tester.pumpAndSettle();
      await prepare;
      final renderer = tester.widget<FlowChapterRenderer>(
        find.byType(FlowChapterRenderer),
      );
      expect(renderer.windowTextIndex!.end, windows.characterCount);
      expect(renderer.showChapterTitle, isFalse);
      expect(reader.reads.last, windows.ends.length - 1);
      update(() => preview = false);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .windowTextIndex!
            .start,
        0,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'paged jump and explicit select all use whole chapter without changing global ranges',
    (tester) async {
      final original = chapter();
      final reader = _Windows(original);
      final windows = reader.chapterWindows(0)!;
      FlowPagination? pagination;
      TextOffsetLocator? saved;
      var fullReads = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FlowWindowChapterView(
              reader: reader,
              windows: windows,
              loadChapter: () async {
                fullReads++;
                return original;
              },
              initialPosition: const TextOffsetLocator(
                chapterIndex: 0,
                offset: 0,
              ),
              preferences: const TextReadingPreferences(),
              onPositionChanged: (value) => saved = value,
              onChapterSelected: (_) {},
              onPaginationChanged: (value) => pagination = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      pagination!.onPageSelected(pagination!.pageCount * 2 ~/ 3);
      await tester.pumpAndSettle();
      expect(saved!.textRange!.start, greaterThan(windows.characterCount ~/ 2));
      expect(fullReads, 0);
      final area = find.byType(SelectionArea).first;
      Actions.invoke(
        tester.element(area),
        const SelectAllTextIntent(SelectionChangedCause.keyboard),
      );
      await tester.pumpAndSettle();
      expect(fullReads, 1);
      expect(
        tester
            .widget<FlowChapterRenderer>(find.byType(FlowChapterRenderer))
            .chapter
            .text,
        original.text,
      );
      final selected = tester
          .widget<SelectionContainer>(
            find.byWidgetPredicate(
              (w) => w is SelectionContainer && w.child is Listener,
            ),
          )
          .delegate!
          .getSelectedContent();
      expect(
        FlowTextIndex.normalize(selected!.plainText) ==
            FlowTextIndex(original).text,
        isTrue,
        reason: 'Keyboard select-all covers the whole logical chapter',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
