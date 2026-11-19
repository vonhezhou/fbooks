import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const source =
      '<p id="a" style="font:italic 500 1em/1.2em serif">Alpha '
      '<strong style="font:18px serif">Normal</strong> Omega.</p>'
      '<table style="font:italic 700 18px serif"><tr>'
      '<th style="font:18px serif">Header</th>'
      '<td style="font:inherit">Cell</td></tr></table>';

  test('font resets semantic strong and header defaults while preserving inherited faces', () {
    final parsed = parseFlowHtml(source, preserveBlockStyles: true);
    final block = parsed.blocks.first;
    expect(block.fontWeight, 500);
    expect(block.fontStyle, FlowFontStyle.italic);
    expect(block.inlines.map((run) => run.fontWeight), [500, 400, 500]);
    expect(block.inlines.map((run) => run.fontStyle), [
      FlowFontStyle.italic,
      FlowFontStyle.normal,
      FlowFontStyle.italic,
    ]);
    final cells = parsed.blocks.last.table!.cellInlines.single;
    expect(cells.first.single.fontWeight, 400);
    expect(cells.first.single.fontStyle, FlowFontStyle.normal);
    expect(cells.last.single.fontWeight, 700);
    expect(cells.last.single.fontStyle, FlowFontStyle.italic);
  });

  test(
    'font projection keeps canonical anchors, revision and old text ranges',
    () {
      final old = parseFlowHtml(source);
      final styled = parseFlowHtml(source, preserveBlockStyles: true);
      FlowTextIndex index(FlowHtmlContent content) => FlowTextIndex(
        FlowChapter(
          index: 0,
          title: '',
          text: content.text,
          blocks: content.blocks,
        ),
      );
      expect(styled.text, old.text);
      expect(styled.anchors, old.anchors);
      expect(index(styled).revision, index(old).revision);
      expect(
        index(styled).textFor(index(old).range(0, 16)),
        'Alpha Normal Omega',
      );
      expect(old.blocks.first.fontWeight, isNull);
      expect(old.blocks.first.fontStyle, isNull);
    },
  );

  test('font shorthand cannot reset a marker from inner text', () {
    final parsed = parseFlowHtml(
      '<ol style="font:italic 700 18px serif"><li><b style="font:18px serif">Normal item</b></li></ol>',
      preserveBlockStyles: true,
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    final item = parsed.blocks.single.children.single;
    expect(item.fontWeight, 700);
    expect(item.fontStyle, FlowFontStyle.italic);
    expect(item.inlines.single.fontWeight, 400);
    expect(item.inlines.single.fontStyle, FlowFontStyle.normal);
  });
}
