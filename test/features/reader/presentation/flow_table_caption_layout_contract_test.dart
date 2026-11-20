import 'package:fbooks/features/reader/presentation/flow_table_caption_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'spaced captions wrap at grid width and dry layout preserves all caption offsets',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: _Sample(
                captions: [
                  'Caption',
                  'A long caption with many short words that must wrap without widening the table',
                ],
              ),
            ),
          ),
        ),
      );
      final render = tester.renderObject<RenderFlowTableCaptionLayout>(
        find.byType(FlowTableCaptionLayout),
      );
      expect(render.size.width, 200);
      expect(render.getDryLayout(render.constraints), render.size);
      final texts = tester
          .renderObjectList<RenderParagraph>(find.byType(RichText))
          .where(
            (p) =>
                p.text.toPlainText().contains('Caption') ||
                p.text.toPlainText().startsWith('A long'),
          )
          .toList();
      expect(texts.map((p) => p.size.width), everyElement(200));
      expect(texts.last.size.height, greaterThan(texts.first.size.height));
      final table = tester.renderObject<RenderBox>(
        find.byKey(const Key('grid')),
      );
      expect(
        table.localToGlobal(Offset.zero).dy,
        closeTo(
          texts.last.localToGlobal(Offset(0, texts.last.size.height)).dy,
          .01,
        ),
      );
      expect(
        render.size.height,
        closeTo(
          texts.fold<double>(30, (total, p) => total + p.size.height),
          .01,
        ),
      );
    },
  );

  for (final direction in TextDirection.values) {
    testWidgets(
      'unbreakable caption expands shared grid and scrolls together $direction',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: _Sample(
                  direction: direction,
                  captions: [
                    'SupercalifragilisticexpialidociousSupercalifragilisticexpialidocious',
                  ],
                ),
              ),
            ),
          ),
        );
        final render = tester.renderObject<RenderFlowTableCaptionLayout>(
          find.byType(FlowTableCaptionLayout),
        );
        final table = tester.renderObject<RenderBox>(
          find.byKey(const Key('grid')),
        );
        final caption = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .singleWhere((p) => p.text.toPlainText().startsWith('Super'));
        expect(render.size.width, greaterThan(300));
        expect(table.size.width, render.size.width);
        expect(caption.size.width, render.size.width);
        expect(render.getDryLayout(render.constraints), render.size);
        final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
        expect(
          scroll.position.maxScrollExtent,
          closeTo(render.size.width - 300, .01),
        );
        final captionBefore = caption.localToGlobal(Offset.zero);
        final tableBefore = table.localToGlobal(Offset.zero);
        scroll.position.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump();
        expect(
          caption.localToGlobal(Offset.zero).dx - captionBefore.dx,
          closeTo(table.localToGlobal(Offset.zero).dx - tableBefore.dx, .01),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}

class _Sample extends StatelessWidget {
  const _Sample({required this.captions, this.direction = TextDirection.ltr});
  final List<String> captions;
  final TextDirection direction;
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: direction,
    child: SizedBox(
      width: 300,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: FlowTableCaptionLayout(
          availableWidth: 300,
          captions: [
            for (final caption in captions)
              Text(caption, style: const TextStyle(fontSize: 18)),
          ],
          table: const SizedBox(key: Key('grid'), width: 200, height: 30),
        ),
      ),
    ),
  );
}
