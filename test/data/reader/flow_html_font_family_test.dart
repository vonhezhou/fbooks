import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const source =
      '<pre id="a">Code <span style="font-family:initial">Reset</span> '
      '<span style="font-family:unset">Inherited</span></pre>'
      '<ol style="font-family:BookMissing,serif"><li><span style="font:18px Other,monospace">Item</span></li></ol>'
      '<table style="font:18px BookMissing,serif"><tr><th>Header</th>'
      '<td style="font-family:initial">Cell</td></tr></table>';
  test(
    'computed family lists and explicit default survive every text owner',
    () {
      final content = parseFlowHtml(source, preserveBlockStyles: true);
      final pre = content.blocks.first;
      expect(pre.fontFamilies, ['monospace']);
      expect(pre.inlines.map((run) => run.fontFamilies), [
        ['monospace'],
        <String>[],
        ['monospace'],
        ['monospace'],
      ]);
      final item = content.blocks[1];
      expect(item.fontFamilies, ['BookMissing', 'serif']);
      expect(item.inlines.single.fontFamilies, ['Other', 'monospace']);
      final cells = content.blocks.last.table!.cellInlines.single;
      expect(cells.first.single.fontFamilies, ['BookMissing', 'serif']);
      expect(cells.last.single.fontFamilies, isEmpty);
    },
  );
  test(
    'family list serialization preserves quoted commas and escaped names',
    () {
      final content = parseFlowHtml(
        r'''<p style='font-family:"Book, Face", \42 ook\ Face, serif'>Alpha</p>''',
        preserveBlockStyles: true,
      );
      expect(content.blocks.single.fontFamilies, [
        'Book, Face',
        'Book Face',
        'serif',
      ]);
      expect(content.blocks.single.inlines.single.fontFamilies, [
        'Book, Face',
        'Book Face',
        'serif',
      ]);
      expect(content.blocks.single.inlines.single.fontFamily, 'Book, Face');
    },
  );
  test(
    'family computation preserves legacy metadata, revision and old ranges',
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
      expect(old.blocks.first.fontFamilies, isNull);
      expect(
        old.blocks.first.inlines.every((run) => run.fontFamilies == null),
        isTrue,
      );
      expect(styled.anchors, old.anchors);
      expect(styled.text, old.text);
      expect(index(styled).revision, index(old).revision);
      expect(index(styled).textFor(index(old).range(0, 9)), 'Code Reset');
    },
  );
}
