import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_text_decoration_line.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const underline = FlowTextDecorationLine.underline;
  const overline = FlowTextDecorationLine.overline;
  const strike = FlowTextDecorationLine.lineThrough;
  const source =
      '<p id="a" style="text-decoration:underline">Alpha '
      '<span style="text-decoration:none">Reset</span> <s>Strike</s></p>'
      '<p><u style="text-decoration:none">Clear</u> <ins>Inserted</ins></p>'
      '<table style="text-decoration-line:overline"><tr><th>Header</th>'
      '<td style="text-decoration:none">Cell</td></tr></table>';
  test('propagated lines survive inline none and table cell none', () {
    final content = parseFlowHtml(source, preserveBlockStyles: true);
    expect(content.blocks.first.inlines.map((run) => run.decorationLines), [
      {underline},
      {underline},
      {underline},
      {underline, strike},
    ]);
    expect(content.blocks[1].inlines.first.decorationLines, isEmpty);
    expect(content.blocks[1].inlines.last.decorationLines, {underline});
    final cells = content.blocks.last.table!.cellInlines.single;
    expect(cells.first.single.decorationLines, {overline});
    expect(cells.last.single.decorationLines, {overline});
  });
  test(
    'atomic inline and display contents boundaries survive semantic flattening',
    () {
      final content = parseFlowHtml(
        '<p style="text-decoration:underline">Alpha '
        '<span style="display:inline-block;text-decoration:overline">Atomic</span> '
        '<span style="display:contents;text-decoration:line-through">Contents</span></p>',
        preserveBlockStyles: true,
      );
      final runs = content.blocks.single.inlines;
      expect(runs.firstWhere((run) => run.text == 'Atomic').decorationLines, {
        overline,
      });
      expect(runs.firstWhere((run) => run.text == 'Contents').decorationLines, {
        underline,
      });
    },
  );
  test(
    'decoration metadata preserves old revisions, anchors and source quotes',
    () {
      final old = parseFlowHtml(source);
      final styled = parseFlowHtml(source, preserveBlockStyles: true);
      FlowTextIndex index(FlowHtmlContent value) => FlowTextIndex(
        FlowChapter(
          index: 0,
          title: '',
          text: value.text,
          blocks: value.blocks,
        ),
      );
      expect(
        old.blocks.first.inlines.every((run) => run.decorationLines == null),
        isTrue,
      );
      expect(styled.text, old.text);
      expect(styled.anchors, old.anchors);
      expect(index(styled).revision, index(old).revision);
      expect(index(styled).textFor(index(old).range(0, 10)), 'Alpha Reset');
    },
  );
}
