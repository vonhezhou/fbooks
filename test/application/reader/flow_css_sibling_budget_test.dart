import 'package:fbooks/application/reader/flow_css.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

void main() {
  for (final (condition, expected) in [
    (':first-child', 'a'),
    (':not(:first-child)', 'b'),
  ]) {
    test(
      'sibling indexing charges the full scan and discards all results: $condition',
      () {
        final document = html.parse(
          '<style>section > $condition{font-weight:bold}</style>'
          '<section><p id="a">Alpha</p><!--between-->text<p id="b">Beta</p></section>',
        );
        expect(
          resolveFlowCss(
            document,
            properties: {'font-weight'},
          ).keys.map((e) => e.id),
          [expected],
        );
        // 索引必须处理真实展开名；耗尽不能成为 not 的假条件或留下早期命中。
        document
            .querySelector('section')!
            .append(dom.Element.tag('x' * 1048576));
        expect(resolveFlowCss(document, properties: {'font-weight'}), isEmpty);
      },
    );
  }
}
