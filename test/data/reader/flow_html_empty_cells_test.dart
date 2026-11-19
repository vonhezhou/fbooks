import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (body, style, hidden) in [
    ('', '', true),
    (' \t\n', '', true),
    ('<!--comment-->', '', true),
    ('<script>ignored</script>', '', true),
    ('A', '', false),
    ('&nbsp;', '', false),
    ('<span></span>', '', false),
    ('<br>', '', false),
    (' ', 'white-space:pre', false),
    ('\n', 'white-space:pre-wrap', false),
    ('<img src="missing.png">', '', false),
    ('<math><mi>x</mi></math>', '', false),
  ]) {
    test(
      'empty-cell content classification hidden=$hidden body=$body style=$style',
      () {
        final result = parseFlowHtml(
          '<table style="empty-cells:hide"><tr><td style="$style">$body</td></tr></table>',
          preserveBlockStyles: true,
        );
        expect(
          result
              .blocks
              .first
              .table!
              .cellStyles
              .single
              .single
              .hideEmptyDecoration,
          hidden,
        );
      },
    );
  }
  test('show and initial reset hide while source text and anchors stay unchanged', () {
    const source =
        '<table style="empty-cells:hide"><tr><td id="a"></td><td style="empty-cells:show"></td><td style="empty-cells:initial"></td><td id="b">Beta</td></tr></table>';
    final full = parseFlowHtml(source, preserveBlockStyles: true);
    final legacy = parseFlowHtml(source);
    expect(
      full.blocks.single.table!.cellStyles.single.map(
        (c) => c.hideEmptyDecoration,
      ),
      [true, false, false, false],
    );
    expect(
      FlowTextIndex.normalize(full.text),
      FlowTextIndex.normalize(legacy.text),
    );
    expect(full.anchors, legacy.anchors);
    expect(legacy.blocks.single.table!.cellStyles, isEmpty);
  });
}
