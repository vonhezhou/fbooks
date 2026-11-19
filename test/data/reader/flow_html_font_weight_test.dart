import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const source = '''<h2>Heading <span style="font-weight:normal">Normal</span> <strong>Heavy</strong></h2>
    <p id="body" style="font-weight:500">Medium <b>Bold</b> <span style="font-weight:unset">Inherited</span></p>
    <table><tr><th>Header</th><td style="font-weight:300">Cell</td></tr></table>''';
  test('explicit weights preserve original normal reset, emphasis and table headers', () {
    final result = parseFlowHtml(source, preserveBlockStyles: true);
    final heading = result.blocks[0];
    expect(heading.fontWeight, 700);
    expect(heading.inlines.map((i) => i.fontWeight), [700, 400, 700, 900]);
    expect(result.blocks[1].fontWeight, 500);
    expect(result.blocks[1].inlines.map((i) => i.fontWeight), [
      500,
      700,
      500,
      500,
    ]);
    expect(result.blocks[2].table!.cellInlines[0][0].single.fontWeight, 700);
    expect(result.blocks[2].table!.cellInlines[0][1].single.fontWeight, 300);
  });

  test('legacy default keeps original metadata and canonical revisions', () {
    final old = parseFlowHtml(source);
    final result = parseFlowHtml(source, preserveBlockStyles: true);
    expect(old.blocks[0].fontWeight, isNull);
    expect(old.blocks[0].inlines.every((i) => i.fontWeight == null), isTrue);
    expect(old.blocks[0].inlines.last.strong, isTrue);
    expect(result.anchors, old.anchors);
    FlowTextIndex index(FlowHtmlContent content) => FlowTextIndex(
      FlowChapter(
        index: 0,
        title: '',
        text: content.text,
        blocks: content.blocks,
      ),
    );
    expect(index(result).revision, index(old).revision);
    expect(index(result).textFor(index(old).range(0, 7)), 'Heading');
  });

  test(
    'list owner keeps its marker weight independently of nested text overrides',
    () {
      final result = parseFlowHtml(
        '<ol style="font-weight:600"><li><span style="font-weight:normal">Normal item</span></li></ol>',
        preserveBlockStyles: true,
        listMarkerMode: FlowListMarkerMode.decoration,
      );
      final item = result.blocks.single.children.single;
      expect(item.fontWeight, 600);
      expect(item.inlines.single.fontWeight, 400);
      expect(item.marker, '1.');
    },
  );
}
