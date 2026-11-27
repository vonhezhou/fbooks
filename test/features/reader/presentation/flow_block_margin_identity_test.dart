import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_block_margin_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pixel = base64Decode(
    'R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==',
  );
  late Map<String, Uint8List> images;
  late List<FlowBlock> blocks;
  setUp(() {
    images = {
      for (final name in ['A', 'B', 'C', 'D'])
        '$name.gif': Uint8List.fromList(pixel),
    };
    blocks = parseFlowHtml(
      [
        for (final name in ['A', 'B', 'C', 'D'])
          '<div style="margin:4px 0"><p>Block $name</p><img src="$name.gif"/></div>',
      ].join(),
      preserveBlockStyles: true,
      resolveImage: (name) => images[name],
    ).blocks;
    expect(blocks.length, 4);
  });

  Widget app(List<FlowBlock> band) => MaterialApp(
    home: Scaffold(
      body: FlowBlockMarginView(
        blocks: band,
        preferences: const TextReadingPreferences(),
        foreground: Colors.black,
        buildLeaf:
            (
              block,
              width, {
              required removeQuoteIndent,
              required removeListIndent,
              required markerGutterCredit,
            }) => block.kind == FlowBlockKind.image
            ? Image.memory(block.imageBytes!, width: 8, height: 8)
            : Text(block.text),
      ),
    ),
  );

  Finder image(String name) => find.byWidgetPredicate(
    (widget) =>
        widget is Image &&
        widget.image is MemoryImage &&
        identical((widget.image as MemoryImage).bytes, images['$name.gif']),
  );

  testWidgets(
    'retiring a margin-band prefix preserves overlapping text and image states',
    (tester) async {
      await tester.pumpWidget(app(blocks.take(3).toList()));
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(
        find.text('Block B'),
      );
      final imageState = tester.state(image('B'));
      await tester.pumpWidget(app(blocks.skip(1).toList()));
      await tester.pumpAndSettle();
      expect(tester.renderObject(find.text('Block B')), same(paragraph));
      expect(tester.state(image('B')), same(imageState));
      expect(find.text('Block A'), findsNothing);
      expect(find.text('Block D'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'repeated block instances keep distinct states when their prefix retires',
    (tester) async {
      final repeated = blocks[1];
      await tester.pumpWidget(app([blocks[0], repeated, repeated]));
      await tester.pumpAndSettle();
      final previous = [
        for (final element in image('B').evaluate())
          (element as StatefulElement).state,
      ];
      expect(previous.length, 2);
      expect(identical(previous[0], previous[1]), isFalse);
      await tester.pumpWidget(app([repeated, repeated, blocks[3]]));
      await tester.pumpAndSettle();
      final current = [
        for (final element in image('B').evaluate())
          (element as StatefulElement).state,
      ];
      expect(current, orderedEquals(previous));
      expect(find.text('Block B'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );
}
