import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('non printable statement at rule heads discard only the statement', () {
    for (final head in [
      '@import "base.css" screen\u000bbad;',
      '@namespace x\u000bbad url("urn:book");',
      '@charset UTF\u000b8;',
    ]) {
      final source = '${head}p{font-style:italic}';
      final sheet = parseFlowCssStyleSheet(source);
      final printed = FlowCssPrinter();
      sheet.visit(printed);
      final cloned = FlowCssPrinter();
      sheet.clone().visit(cloned);
      for (final css in [source, printed.toString(), cloned.toString()]) {
        final document = html.parse('<style>$css</style><p>Text</p>');
        expect(
          resolveFlowCss(document, properties: {'font-style'})[document
              .querySelector('p')],
          {'font-style': 'italic'},
          reason: css,
        );
      }
    }
  });
}
