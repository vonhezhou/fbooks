import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (type, matches, weight) in <(String, bool, int)>[
    ('*|/**/p', true, 1),
    (r'*/* \70 : */|p', true, 1),
    ('*/**/|p', true, 1),
    (r'*/* | : " ] ) url(probe.png) */|/* after */\70', true, 1),
    (r'*/**//**/|/**//**/\70', true, 1),
    ('|/**/p', false, 1),
    ('|/* empty */*', false, 0),
    ('*/* prefix */|/* type */*', true, 0),
    (r'*/**/|/**/\2a', false, 1),
  ]) {
    for (final negated in [false, true]) {
      test('namespace token comments $type negated=$negated', () {
        final selector = negated
            ? '.target:n\\6f t(/* before */$type/* after */)'
            : '$type/**/.target';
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
            '<style>$candidate</style><p class="target">Alpha</p>',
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
          [0, 0, 1, weight],
        );
      });
    }
  }
  test('namespace comments never join names or erase actual whitespace', () {
    for (final type in [
      '* /**/|p',
      '*/**/ |p',
      '*| /**/p',
      '*|/**/ p',
      '*|p/**/p',
      '*/**/|p/**/p',
      '|/**/p/**/p',
      '*|/* unterminated p',
    ]) {
      for (final selector in ['$type.target', '.target:not($type)']) {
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
            '<style>$candidate</style><p class="target">Alpha</p>',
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
