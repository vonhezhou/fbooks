import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (condition, matches) in <(String, bool)>[
    ('./**/note', true),
    (r'./* \70 : ] */\6e ote', true),
    ('./**//**/missing', false),
    (':/**/empty', false),
    (r':/* \70 ) url(probe.png) */f\69 rst-child', true),
    (':/**/root', false),
    (':/**/nth-child(2n+1)', true),
    (r':/* before */nth-\63 hild(2\6e/**/+1)', true),
    (':/**/nth-last-child(1)', true),
    (':/**/nth-of-type(odd)', true),
    (':/**/nth-last-of-type(2n)', false),
  ]) {
    for (final negated in [false, true]) {
      test('punctuator comment $condition negated=$negated', () {
        final selector = negated
            ? 'p:/* head \\x */n\\6f t(/* before */$condition/* after */)'
            : 'p$condition';
        expect(flowCssSupportsSelector(selector), isTrue, reason: selector);
        final source =
            '@supports selector($selector){$selector{font-weight:bold}}';
        final sheet = parseFlowCssStyleSheet(source);
        final printer = FlowCssPrinter();
        sheet.visit(printer);
        final clone = FlowCssPrinter();
        sheet.clone().visit(clone);
        for (final candidate in [
          source,
          printer.toString(),
          clone.toString(),
        ]) {
          final document = html.parse(
            '<style>$candidate</style><p class="note">Alpha</p>',
          );
          expect(
            resolveFlowCss(document, properties: {'font-weight'})[document
                .querySelector('p')]?['font-weight'],
            matches != negated ? 'bold' : null,
            reason: candidate,
          );
        }
        final rule =
            parseFlowCssStyleSheet('$selector{font-weight:bold}')
                    .topLevels
                    .single
                as css.RuleSet;
        expect(
          flowCssSelectorSpecificity(rule.selectorGroup!.selectors.single),
          [0, 0, 1, 1],
        );
      });
    }
  }
  test('commented not heads preserve direct and universal negation', () {
    for (final selector in [
      r'p:/**/not(.missing)',
      r'p:/**/n\6f t(*|missing)',
    ]) {
      expect(flowCssSupportsSelector(selector), isTrue);
      final document = html.parse(
        '<style>$selector{font-weight:bold}</style><p>Alpha</p>',
      );
      expect(
        resolveFlowCss(document, properties: {'font-weight'})[document
            .querySelector('p')]?['font-weight'],
        'bold',
      );
    }
  });
  test('comments cannot split one token, conceal whitespace or activate unknown pseudo kinds', () {
    for (final condition in [
      '#/**/id',
      '. /**/note',
      './**/ note',
      './* unterminated note',
      '.no/**/te',
      ': /**/empty',
      ':/**/ empty',
      ':emp/**/ty',
      ':/**/not/**/(.missing)',
      ':/**/nth-child/**/(1)',
      ':/**/unknown',
      ':/**/hover',
      '::/**/empty',
    ]) {
      for (final selector in ['p$condition', 'p:not($condition)']) {
        expect(
          flowCssSupportsSelector(selector),
          isNot(isTrue),
          reason: selector,
        );
        final source = '$selector{font-weight:bold}';
        final printer = FlowCssPrinter();
        parseFlowCssStyleSheet(source).visit(printer);
        for (final candidate in [source, printer.toString()]) {
          final document = html.parse(
            '<style>$candidate</style><p id="id" class="note">Alpha</p>',
          );
          expect(
            resolveFlowCss(document, properties: {'font-weight'}),
            isEmpty,
            reason: candidate,
          );
        }
      }
    }
  });
}
