import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_attribute_value.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('comment bytes remain inside the complete attribute field budget', () {
    final source = '[x/*${'a' * 65529}*/]';
    expect(source.length, 65536);
    expect(parseFlowCssAttributeValue(source, 0)!.end, source.length);
    expect(parseFlowCssAttributeValue('[x/*${'a' * 65530}*/]', 0), isNull);
  });
  for (final (attribute, value) in <(String, String)>[
    ('[/**/data-x]', 'word'),
    ('[data-x/**/]', 'word'),
    ('[data-x/**/=word]', 'word'),
    ('[data-x=/**/word]', 'word'),
    ('[data-x=word/**/]', 'word'),
    ('[data-x=word/**/i]', 'WORD'),
    ('[data-x=wo/**/i]', 'WO'),
    ('[data-x="WORD"/**/i/**/]', 'word'),
    ('[data-x=word/**/s]', 'word'),
    ('[data-x~/**/=word]', 'yes word'),
    ('[data-x|/**/=word]', 'word-part'),
    ('[data-x^/**/=word]', 'wordpart'),
    (r'[data-x$/**/=word]', 'yesword'),
    ('[data-x*/**/=word]', 'yeswordpart'),
    ('[/**/data-x/**/~/**/=/**/word/**/i/**/]', 'yes WORD'),
    ('[data-x/*one*//*two*/="word"]', 'word'),
    ('[data-x/* ]#fake.fake,=url(probe.png) */="word"]', 'word'),
    ('[data-x/* outer /* inner */="word"]', 'word'),
    ('[data-x="/*literal*/"/**/s]', '/*literal*/'),
    (r'[data-\78/**/=\77 ord/**/\69]', 'WORD'),
    ('[data-x~/*\n comment \r\n*/=word]', 'yes word'),
  ]) {
    for (final negated in [false, true]) {
      test('field comments preserve tokens, negated=$negated: $attribute', () {
        final selector = negated ? 'p/**/:not($attribute)' : 'p/**/$attribute';
        expect(flowCssSupportsSelector(selector), isTrue, reason: selector);
        final source =
            '@supports selector($selector) {$selector{font-weight:bold}}';
        final sheet = parseFlowCssStyleSheet(source);
        final printer = FlowCssPrinter();
        sheet.visit(printer);
        final clone = FlowCssPrinter();
        sheet.clone().visit(clone);
        for (final css in [source, printer.toString(), clone.toString()]) {
          final document = html.parse(
            '<style>$css</style><p id="a">Alpha</p><p id="b">Beta</p>',
          );
          document.getElementById('a')!.attributes['data-x'] = value;
          final styles = resolveFlowCss(document, properties: {'font-weight'});
          expect(
            styles[document.getElementById('a')]?['font-weight'],
            negated ? null : 'bold',
            reason: css,
          );
          expect(
            styles[document.getElementById('b')]?['font-weight'],
            negated ? 'bold' : null,
            reason: css,
          );
        }
      });
    }
  }

  test(
    'comments cannot join identifier tokens or hide actual operator whitespace',
    () {
      for (final attribute in [
        '[data-/**/x=word]',
        '[data-x=wo/**/rd]',
        '[data-x=word i/**/s]',
        '[data-x=word i/**/extra]',
        '[data-x~/**/ =word]',
        '[data-x~ /**/=word]',
        '[data-x~/*unterminated=word]',
        '[data-x/*unterminated]',
        '[data-x=word/*unterminated]',
        '[data-x=word/**/z]',
      ]) {
        for (final selector in ['p$attribute', 'p:not($attribute)']) {
          expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
          final source = '$selector{font-weight:bold}';
          final sheet = parseFlowCssStyleSheet(source);
          final printer = FlowCssPrinter();
          sheet.visit(printer);
          for (final css in [source, printer.toString()]) {
            final document = html.parse(
              '<style>$css</style><p data-x="word">Alpha</p>',
            );
            expect(
              resolveFlowCss(document, properties: {'font-weight'}),
              isEmpty,
              reason: css,
            );
          }
        }
      }
    },
  );
}
