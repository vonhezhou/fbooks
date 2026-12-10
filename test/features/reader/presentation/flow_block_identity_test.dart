import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pixel = base64Decode(
    'R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==',
  );
  late Map<String, Uint8List> images;
  late Map<String, List<FlowBlock>> sections;
  late FlowChapter full;
  late FlowTextIndex index;
  TextOffsetLocator? saved;

  setUp(() {
    images = {
      for (final name in ['A', 'B', 'C', 'D']) name: Uint8List.fromList(pixel),
    };
    sections = {
      for (final name in images.keys)
        name: [
          FlowBlock.text([
            FlowInline(text: 'Block $name. ${'Stable reading text. ' * 12}'),
          ]),
          FlowBlock.image(images[name], imageWidth: 8, imageHeight: 8),
        ],
    };
    final blocks = sections.values.expand((value) => value).toList();
    full = FlowChapter(
      index: 0,
      sourceKey: 'chapter:stable',
      title: 'Stable chapter',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
    index = FlowTextIndex(full);
    saved = null;
  });

  Widget app(List<FlowBlock> blocks, {double fontSize = 18}) {
    final chapter = FlowChapter(
      index: full.index,
      sourceKey: full.sourceKey,
      title: full.title,
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
    final start = index.text.indexOf(
      FlowTextIndex.normalize(blocks.first.text),
    );
    final anchor = index.text.indexOf('BlockB') + 8;
    return MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: FlowChapterRenderer(
          chapter: chapter,
          showChapterTitle: false,
          windowTextIndex: FlowTextIndex.window(
            content: chapter,
            chapterKey: index.chapterKey,
            revision: index.revision,
            start: start,
            chapterLength: index.text.length,
          ),
          initialPosition: TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            textRange: index.range(anchor, anchor),
          ),
          preferences: TextReadingPreferences(fontSize: fontSize),
          onPositionChanged: (value) => saved = value,
          onChapterSelected: (_) {},
        ),
      ),
    );
  }

  List<FlowBlock> band(List<String> names) => [
    for (final name in names) ...sections[name]!,
  ];
  Finder paragraph(String name) => find.byWidgetPredicate(
    (widget) =>
        widget is RichText &&
        widget.text.toPlainText().startsWith('Block $name.'),
  );
  Finder image(String name) => find.byWidgetPredicate((widget) {
    if (widget is! Image) return false;
    final provider = widget.image is ResizeImage
        ? (widget.image as ResizeImage).imageProvider
        : widget.image;
    return provider is MemoryImage && identical(provider.bytes, images[name]);
  });

  testWidgets(
    'plain window handover preserves overlapping text and image state',
    (tester) async {
      await tester.pumpWidget(app(band(['A', 'B', 'C'])));
      await tester.pumpAndSettle();
      final before = tester.renderObject<RenderParagraph>(paragraph('B'));
      final imageState = tester.state(image('B'));
      final position = saved!.textRange!;

      await tester.pumpWidget(app(band(['B', 'C', 'D'])));
      await tester.pumpAndSettle();

      expect(tester.renderObject(paragraph('B')), same(before));
      expect(tester.state(image('B')), same(imageState));
      expect(paragraph('A'), findsNothing);
      expect(paragraph('D'), findsOneWidget);
      expect(saved!.textRange!.start, position.start);
      expect(saved!.textRange!.revision, position.revision);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('retained text still relayouts after font preference changes', (
    tester,
  ) async {
    await tester.pumpWidget(app(band(['A', 'B', 'C'])));
    await tester.pumpAndSettle();
    final paragraphBefore = tester.renderObject<RenderParagraph>(
      paragraph('B'),
    );
    final height = paragraphBefore.size.height;
    final position = saved!.textRange!;

    await tester.pumpWidget(app(band(['B', 'C', 'D']), fontSize: 26));
    await tester.pumpAndSettle();

    final after = tester.renderObject<RenderParagraph>(paragraph('B'));
    expect(after, same(paragraphBefore));
    expect(after.size.height, greaterThan(height));
    expect(saved!.textRange!.start, position.start);
    expect(tester.takeException(), isNull);
  });

  testWidgets('repeated plain blocks retain distinct overlapping states', (
    tester,
  ) async {
    final repeated = band(['A', 'B', 'B', 'D']);
    full = FlowChapter(
      index: full.index,
      sourceKey: full.sourceKey,
      title: full.title,
      text: flowBlocksText(repeated),
      blocks: repeated,
    );
    index = FlowTextIndex(full);
    await tester.pumpWidget(app(band(['A', 'B', 'B'])));
    await tester.pumpAndSettle();
    final paragraphs = [
      for (final element in paragraph('B').evaluate()) element.renderObject,
    ];
    final imageStates = [
      for (final element in image('B').evaluate())
        (element as StatefulElement).state,
    ];
    expect(paragraphs.length, 2);
    expect(identical(paragraphs[0], paragraphs[1]), isFalse);

    await tester.pumpWidget(app(band(['B', 'B', 'D'])));
    await tester.pumpAndSettle();

    expect([
      for (final element in paragraph('B').evaluate()) element.renderObject,
    ], orderedEquals(paragraphs));
    expect([
      for (final element in image('B').evaluate())
        (element as StatefulElement).state,
    ], orderedEquals(imageStates));
    expect(tester.takeException(), isNull);
  });
}
