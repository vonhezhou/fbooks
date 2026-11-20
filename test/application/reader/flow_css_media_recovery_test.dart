import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('damaged media heads retain group boundaries and later rules through print and clone', () {
    _check('@media screen\u000bbad{p{font-weight:bold}}p{font-style:italic}');
  });

  test('empty, incomplete and statement media heads cannot become unconditional groups', () {
    for (final source in [
      '@media {p{font-weight:bold}}p{font-style:italic}',
      '@media screen and {p{font-weight:bold}}p{font-style:italic}',
      '@media screen;p{font-style:italic}',
    ]) {
      _check(source);
    }
  });
}

void _check(String source) {
  final sheet = parseFlowCssStyleSheet(source);
  final printed = FlowCssPrinter();
  sheet.visit(printed);
  final cloned = FlowCssPrinter();
  sheet.clone().visit(cloned);
  for (final css in [source, printed.toString(), cloned.toString()]) {
    final document = html.parse('<style>$css</style><p>Text</p>');
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      )[document.querySelector('p')],
      {'font-style': 'italic'},
      reason: css,
    );
    expect(document.body!.text, 'Text');
  }
}
