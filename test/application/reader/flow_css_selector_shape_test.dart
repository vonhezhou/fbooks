import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final selector in [
    'p.foo*',
    '[data-x]p',
    '.foo*',
    'p[data-x]p',
    '#a p.foo*',
    '#a + > p',
    '> p',
    '+ p',
    '~ p',
    'p.foo* > span',
    '[data-x=YES i]p',
    'p[data-x] *p',
  ]) {
    test('invalid compound or leading combinator never applies: $selector', () {
      expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
      final source = '$selector{font-weight:bold}';
      final sheet = parseFlowCssStyleSheet(source);
      final printer = FlowCssPrinter();
      sheet.visit(printer);
      final clone = FlowCssPrinter();
      sheet.clone().visit(clone);
      for (final css in [source, printer.toString(), clone.toString()]) {
        final document = html.parse(
          '<style>$css</style><section id="a"><p class="foo" data-x="yes">Alpha<span>Span</span></p><p class="foo" data-x="yes">Beta</p></section><p>After</p>',
        );
        expect(
          resolveFlowCss(document, properties: {'font-weight'}),
          isEmpty,
          reason: css,
        );
      }
    });
  }

  for (final selector in [
    'p.foo[data-x]',
    '*.foo',
    '.foo[data-x]',
    'p[data-x] span',
    'p.foo > span',
    'p.foo + p',
    'p.foo ~ p',
    '*|p.foo',
  ]) {
    test('valid shape still uses existing matching: $selector', () {
      if (!selector.contains('|')) {
        expect(flowCssSupportsSelector(selector), isTrue);
      }
      final document = html.parse(
        '<style>$selector{font-weight:bold}</style><p class="foo" data-x="yes">Alpha<span>Span</span></p><p class="foo" data-x="yes">Beta</p>',
      );
      expect(resolveFlowCss(document, properties: {'font-weight'}), isNotEmpty);
    });
  }
}
