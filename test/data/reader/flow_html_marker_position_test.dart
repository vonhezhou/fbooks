import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (style, expected) in [
    ('list-style-position:inside', false),
    ('list-style-position:outside', true),
    ('list-style-position:initial', true),
    ('list-style:inside decimal', false),
    ('list-style:decimal', true),
    ('list-style-position:inside;list-style-position:bogus', false),
    (r'list-style-position:out\73 ide', true),
    ('list-style-type:decimal', null),
  ]) {
    test('explicit marker position preserves canonical text: $style', () {
      final source =
          '<ol style="$style"><li id="a">Alpha</li><li>Beta</li></ol>';
      final plain = parseFlowHtml(source);
      final decorated = parseFlowHtml(
        source,
        listMarkerMode: FlowListMarkerMode.decoration,
      );
      expect(decorated.blocks.map((b) => b.markerOutside), [
        expected,
        expected,
      ]);
      expect(plain.blocks.every((b) => b.markerOutside == null), isTrue);
      expect(FlowTextIndex.normalize(plain.text), '1.Alpha2.Beta');
      expect(FlowTextIndex.normalize(decorated.text), 'AlphaBeta');
      expect(decorated.anchors['a'], [0]);
    });
  }

  test('position inheritance, unset and initial retain different meanings', () {
    final parsed = parseFlowHtml(
      '''<ol style="list-style-position:inside">
      <li style="list-style-position:inherit">Inherited</li>
      <li style="list-style-position:unset">Unset</li>
      <li style="list-style-position:initial">Initial</li>
      <li style="list-style-position:outside">Outside</li></ol>''',
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    expect(parsed.blocks.map((b) => b.markerOutside), [
      false,
      false,
      true,
      true,
    ]);
  });
}
