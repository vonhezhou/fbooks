import 'dart:async';

import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/epub_open_readable_frame.dart';
import '../../tool/epub_open_performance_metrics.dart';
import '../support/source_visual_capture.dart';

class _Session implements FlowReadingSession, FlowChapterWindowReader {
  _Session({this.windowCharacters = 100});
  final int windowCharacters;
  final chapters = [
    for (var chapter = 0; chapter < 2; chapter++) _chapter(chapter),
  ];
  static FlowChapter _chapter(int chapter) {
    final blocks = [
      for (var line = 0; line < 12; line++)
        FlowBlock.text([
          FlowInline(
            text:
                'Chapter $chapter paragraph $line. Reading keeps the exact source position.',
          ),
        ]),
    ];
    return FlowChapter(
      index: chapter,
      sourceKey: 'source:$chapter',
      title: 'Chapter $chapter',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
  }

  late final windows = [
    for (final chapter in chapters)
      partitionFlowChapter(chapter, targetCharacters: windowCharacters),
  ];
  Completer<FlowChapterWindow>? gate;
  @override
  FlowDocument get document =>
      FlowDocument(publicationId: 'book', chapters: chapters);
  @override
  FlowChapterWindowIndex chapterWindows(int chapter) =>
      windows[chapter].first.index;
  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    final waiting = gate;
    if (waiting != null) {
      gate = null;
      return waiting.future;
    }
    return windows[chapter][window];
  }

  @override
  Future<FlowChapter> loadChapter(int chapter) async => chapters[chapter];
  @override
  Future<void> close() async {}
}

Widget _app(
  _Session session, {
  required TextRange position,
  bool covered = false,
  TextReadingMode mode = TextReadingMode.paged,
  bool spread = false,
}) => MaterialApp(
  theme: sourcePreviewTheme(ThemeData()),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Stack(
      children: [
        Positioned.fill(
          child: FlowBookSelectionView(
            session: session,
            initialPosition: TextOffsetLocator(
              chapterIndex: 0,
              offset: 0,
              textRange: position,
            ),
            preferences: TextReadingPreferences(mode: mode, doublePage: spread),
            snapshotController: FlowPageSnapshotController(),
            onPositionChanged: (_) {},
            onChapterSelected: (_) {},
            onPaginationChanged: (_) {},
          ),
        ),
        if (covered)
          const Positioned.fill(child: ColoredBox(color: Colors.black)),
      ],
    ),
  ),
);

void main() {
  setUpAll(loadSourcePreviewFonts);
  testWidgets(
    'partly clipped scroll glyph is hit inside actual padded viewport',
    (tester) async {
      tester.view.physicalSize = const Size(390, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final session = _Session(windowCharacters: 400);
      final index = FlowTextIndex(session.chapters.first);
      await tester.pumpWidget(
        _app(
          session,
          position: index.range(20, 20),
          mode: TextReadingMode.scroll,
        ),
      );
      await tester.pumpAndSettle();
      final paragraphs = tester
          .renderObjectList<RenderParagraph>(
            find.byElementPredicate(
              (e) =>
                  e is RenderObjectElement && e.renderObject is RenderParagraph,
            ),
          )
          .toList();
      final paragraph = paragraphs.singleWhere(
        (p) => p.text.toPlainText().contains('Chapter 0 paragraph 3.'),
      );
      final text = paragraph.text.toPlainText();
      final start = index.text.indexOf(FlowTextIndex.normalize(text));
      expect(start, greaterThanOrEqualTo(0));
      final raw = FlowTextIndex.paragraphOffset(text, 1);
      final box = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: raw, extentOffset: raw + 1),
          )
          .first;
      final glyphBottom = paragraph.localToGlobal(Offset(0, box.bottom)).dy;
      final scroll = find.descendant(
        of: find.byKey(const Key('flow-content-scroll')),
        matching: find.byType(Scrollable),
      );
      final state = tester.state<ScrollableState>(scroll);
      final clipTop = tester
          .getRect(find.byKey(const Key('flow-content-scroll')))
          .top;
      state.position.jumpTo(state.position.pixels + glyphBottom - clipTop - 1);
      await tester.pumpAndSettle();
      final remaining =
          paragraph.localToGlobal(Offset(0, box.bottom)).dy - clipTop;
      expect(remaining, closeTo(1, .01));
      final result = observeEpubReadableFrame(
        root: tester.element(find.byType(FlowBookSelectionView)),
        publicationId: 'book',
        expectedSource: index.range(start + 1, start + 1),
        frameNumber: 1000,
        observedMonotonicUs: 2000,
      );
      expect(result?.sourceGlyphHit, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final layout in [
    (mode: TextReadingMode.paged, spread: false),
    (mode: TextReadingMode.scroll, spread: false),
    (mode: TextReadingMode.paged, spread: true),
  ]) {
    testWidgets(
      'source glyph is actually visible and registered layout=$layout',
      (tester) async {
        tester.view.physicalSize = const Size(820, 600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final session = _Session();
        final index = FlowTextIndex(session.chapters.first);
        final position = index.range(20, 20);
        await tester.pumpWidget(
          _app(
            session,
            position: position,
            mode: layout.mode,
            spread: layout.spread,
          ),
        );
        await tester.pumpAndSettle();
        Map<String, Object?>? renderSettings;
        final result = observeEpubReadableFrame(
          root: tester.element(find.byType(FlowBookSelectionView)),
          publicationId: 'book',
          expectedSource: position,
          frameNumber: 1000,
          observedMonotonicUs: 2000,
          onReadableSettings: (value) => renderSettings = value,
        );
        expect(result, isNotNull);
        expect(renderSettings!['mode'], layout.mode.name);
        expect(renderSettings!['doublePage'], layout.spread);
        expect(renderSettings!['viewportWidth'], greaterThan(0));
        expect(result!.visibleSourceRange.chapterKey, index.chapterKey);
        expect(result.visibleSourceRange.revision, index.revision);
        expect(result.visibleSourceRange.start, 20);
        expect(result.sourceChapterLength, index.end);
        expect(result.sourceGlyphHit, isTrue);
        expect(result.selectionRegistered, isTrue);
        expect(result.navigationReady, isTrue);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'spinner, covered glyph, wrong book, changed revision and offscreen source cannot count as ready',
    (tester) async {
      final session = _Session();
      final index = FlowTextIndex(session.chapters.first);
      final position = index.range(20, 20);
      final gate = session.gate = Completer<FlowChapterWindow>();
      await tester.pumpWidget(_app(session, position: position));
      EpubReadableFrame? observe({String book = 'book', TextRange? source}) =>
          observeEpubReadableFrame(
            root: tester.element(find.byType(FlowBookSelectionView)),
            publicationId: book,
            expectedSource: source ?? position,
            frameNumber: 1000,
            observedMonotonicUs: 2000,
          );
      expect(observe(), isNull);
      gate.complete(session.windows[0][0]);
      await tester.pumpAndSettle();
      expect(observe(), isNotNull);
      expect(observe(book: 'another'), isNull);
      expect(
        observe(
          source: TextRange(
            chapterKey: index.chapterKey,
            revision: 'changed',
            start: 20,
            end: 20,
          ),
        ),
        isNull,
      );
      expect(
        observe(source: index.range(index.end - 1, index.end - 1)),
        isNull,
      );
      await tester.pumpWidget(_app(session, position: position, covered: true));
      await tester.pumpAndSettle();
      expect(observe(), isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
