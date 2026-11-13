import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  late FlowChapter chapter;
  late TextOffsetLocator position;
  FlowPagination? pagination;
  FlowLinkTarget? selected;
  setUp(() {
    final blocks = [
      const FlowBlock.text(
        [FlowInline(text: 'Semantic heading')],
        kind: FlowBlockKind.heading,
        headingLevel: 2,
      ),
      const FlowBlock.text([
        FlowInline(text: 'Alpha '),
        FlowInline(text: 'Bold', strong: true, fontFamily: 'PublicationFamily'),
        FlowInline(text: ' italic', emphasized: true),
        FlowInline(
          text: ' next',
          linkTarget: FlowLinkTarget(
            chapterIndex: 0,
            anchor: 'note',
            isFootnote: true,
          ),
        ),
        FlowInline(
          text: ' chapter',
          linkTarget: FlowLinkTarget(chapterIndex: 1),
        ),
      ]),
      const FlowBlock.text([
        FlowInline(text: 'Quoted text'),
      ], kind: FlowBlockKind.quote),
      const FlowBlock.text(
        [FlowInline(text: 'Third item')],
        kind: FlowBlockKind.listItem,
        marker: '3.',
        depth: 1,
      ),
      const FlowBlock.text([
        FlowInline(text: 'one\n  two', monospace: true),
      ], kind: FlowBlockKind.preformatted),
      const FlowBlock.text(
        [FlowInline(text: 'עברית')],
        rightToLeft: true,
        alignment: FlowBlockAlignment.end,
      ),
      FlowBlock.image(
        Uint8List.fromList(image.encodePng(image.Image(width: 12, height: 8))),
        alternativeText: 'Source cover',
      ),
      const FlowBlock.table(
        FlowTable(
          rows: [
            ['Cell A', 'Cell B'],
            ['Cell C'],
          ],
        ),
      ),
      const FlowBlock.divider(),
      for (var index = 0; index < 60; index++)
        FlowBlock.text([
          FlowInline(
            text:
                'Tail $index. A long chapter exercises stable selection and layout after a viewport change.',
          ),
        ]),
    ];
    chapter = FlowChapter(
      index: 0,
      title: 'Display title',
      sourceKey: 'semantic:body',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
    position = const TextOffsetLocator(chapterIndex: 0, offset: 0);
    pagination = null;
    selected = null;
  });

  Future<void> pump(WidgetTester tester, {double fontSize = 18}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          textTheme: const TextTheme(
            bodyLarge: TextStyle(fontFamily: 'UserFamily'),
          ),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlowChapterRenderer(
            chapter: chapter,
            initialPosition: position,
            onPositionChanged: (value) => position = value,
            onChapterSelected: (_) =>
                fail('An anchor link must retain its target'),
            onLinkSelected: (value) => selected = value,
            onPaginationChanged: (value) => pagination = value,
            preferences: TextReadingPreferences(
              mode: TextReadingMode.horizontal,
              fontSize: fontSize,
              fontId: 'user',
              firstLineIndent: 2,
              paragraphSpacing: 10,
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final block = chapter.blocks.firstWhere(
        (block) => block.kind == FlowBlockKind.image,
      );
      await precacheImage(
        MemoryImage(block.imageBytes!),
        tester.element(find.byType(FlowChapterRenderer)),
      );
    });
    await tester.pumpAndSettle();
  }

  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'semantic content retains canonical text and ranges at width $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 820);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await pump(tester);
        final paragraphs = tester
            .renderObjectList<RenderParagraph>(
              find.descendant(
                of: find.byType(FlowContentViewport),
                matching: find.byType(RichText),
              ),
            )
            .map((paragraph) => paragraph.text.toPlainText())
            .skip(1)
            .toList();
        final index = FlowTextIndex(chapter);
        expect(FlowTextIndex.normalize(paragraphs.join()), index.text);
        final raw = paragraphs.join();
        final start = raw.indexOf('Bold');
        final range = index.selectionRange(
          paragraphs,
          start,
          start + 4,
          'Bold',
        );
        expect(range, isNotNull);
        expect(index.textFor(range!), 'Bold');
        expect(find.byType(Image), findsOneWidget);
        expect(tester.getSize(find.byType(Image)), const Size(12, 8));
        expect(pagination!.pageCount, greaterThan(3));
        pagination!.onPageSelected(3);
        await tester.pumpAndSettle();
        final before = position.textRange!;
        tester.view.physicalSize = Size(width == 1280 ? 390 : 1280, 820);
        await pump(tester, fontSize: 24);
        expect(position.textRange!.revision, before.revision);
        expect(position.textRange!.start, before.start);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'semantic links retain anchors and user fonts override publication families',
    (tester) async {
      await pump(tester);
      final finder = find
          .byWidgetPredicate(
            (widget) =>
                widget is RichText &&
                widget.text.toPlainText().contains('Alpha '),
          )
          .first;
      final paragraph = tester.renderObject<RenderParagraph>(finder);
      final styles = <TextStyle>[];
      paragraph.text.visitChildren((span) {
        if (span.style != null) styles.add(span.style!);
        return true;
      });
      expect(
        styles.any(
          (style) =>
              style.fontWeight == FontWeight.bold &&
              style.fontFamily == 'UserFamily',
        ),
        isTrue,
      );
      final start = paragraph.text.toPlainText().indexOf('next');
      final box = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: start, extentOffset: start + 4),
          )
          .first;
      await tester.tapAt(paragraph.localToGlobal(box.toRect().center));
      await tester.pumpAndSettle();
      expect(selected?.chapterIndex, 0);
      expect(selected?.anchor, 'note');
      expect(selected?.isFootnote, true);
      selected = null;
      final chapterStart = paragraph.text.toPlainText().indexOf('chapter');
      final chapterBox = paragraph
          .getBoxesForSelection(
            TextSelection(
              baseOffset: chapterStart,
              extentOffset: chapterStart + 7,
            ),
          )
          .first;
      await tester.tapAt(paragraph.localToGlobal(chapterBox.toRect().center));
      await tester.pumpAndSettle();
      expect(selected?.chapterIndex, 1);
      expect(selected?.anchor, isNull);
    },
  );
}
