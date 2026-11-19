import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const source =
      '<p id="body" style="font-style:italic">Italic <span style="font-style:normal">Normal</span> <span style="font-style:unset">Inherited</span></p>'
      '<table style="font-style:italic"><tr><th>Header</th><td style="font-style:initial">Cell</td></tr></table>';
  test(
    'owner style and explicit normal remain distinct in text and table cells',
    () {
      final parsed = parseFlowHtml(source, preserveBlockStyles: true);
      expect(parsed.blocks.first.fontStyle, FlowFontStyle.italic);
      expect(parsed.blocks.first.inlines.map((i) => i.fontStyle), [
        FlowFontStyle.italic,
        FlowFontStyle.normal,
        FlowFontStyle.italic,
        FlowFontStyle.italic,
      ]);
      expect(parsed.blocks.first.inlines[1].emphasized, isFalse);
      expect(parsed.blocks.first.inlines.last.emphasized, isTrue);
      final table = parsed.blocks.last.table!;
      expect(table.cellInlines[0][0].single.fontStyle, FlowFontStyle.italic);
      expect(table.cellInlines[0][1].single.fontStyle, FlowFontStyle.normal);
    },
  );

  test(
    'legacy metadata and canonical ranges retain their previous defaults',
    () {
      final old = parseFlowHtml(source);
      final styled = parseFlowHtml(source, preserveBlockStyles: true);
      expect(old.blocks.first.fontStyle, isNull);
      expect(
        old.blocks.first.inlines.every((i) => i.fontStyle == null),
        isTrue,
      );
      expect(styled.anchors, old.anchors);
      FlowTextIndex index(FlowHtmlContent content) => FlowTextIndex(
        FlowChapter(
          index: 0,
          title: '',
          text: content.text,
          blocks: content.blocks,
        ),
      );
      expect(index(styled).revision, index(old).revision);
      expect(index(styled).textFor(index(old).range(0, 6)), 'Italic');
    },
  );

  test('list marker owner slant is independent of normal inner text', () {
    final parsed = parseFlowHtml(
      '<ol style="font-style:oblique"><li><span style="font-style:normal">Normal item</span></li></ol>',
      preserveBlockStyles: true,
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    final item = parsed.blocks.single.children.single;
    expect(item.fontStyle, FlowFontStyle.italic);
    expect(item.inlines.single.fontStyle, FlowFontStyle.normal);
  });
}
