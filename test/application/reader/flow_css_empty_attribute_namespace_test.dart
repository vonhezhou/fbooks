import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_attribute_value.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

void main() {
  for (final (field, matches) in <(String, bool)>[
    ('[|data-x]', true),
    ('[ |data-x ]', true),
    (r'[/**/|/* ) #fake */data-\78/**/]', true),
    ('[|data-x="Word word-part"]', true),
    ('[|data-x=WORD i]', false),
    ('[|data-x~=WORD i]', true),
    ('[|data-x^=WORD i]', true),
    (r'[|data-x$=PART i]', true),
    ('[|data-x*=WORD i]', true),
    ('[|data-x|=WORD i]', false),
    ('[|lang|=EN]', true),
    ('[|LANG|/**/=EN i]', true),
    ('[|lang=EN s]', false),
    (r'[|lang=\65 n \73]', true),
    ('[|missing]', false),
    ('[|xml]', false),
  ]) {
    for (final negated in [false, true]) {
      test('empty attribute namespace $field negated=$negated', () {
        final selector = negated ? 'p:not($field)' : 'p$field';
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
            '<style>$candidate</style><p data-x="Word word-part" lang="en">Alpha</p>',
          );
          final target = document.querySelector('p')!;
          target.attributes[const dom.AttributeName('ns', 'xml', 'urn:a')] =
              'yes';
          expect(
            resolveFlowCss(
              document,
              properties: {'font-weight'},
            )[target]?['font-weight'],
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
  test('empty namespace field keeps one decoded name and protects even plain fields', () {
    for (final source in [r'[|data-\78=\57 ord i]', r'[|data-x=Word i]']) {
      final token = parseFlowCssAttributeValue(source, 0)!;
      expect(token.name, 'data-x');
      expect(token.value, 'Word');
      expect(token.flag, 'i');
      expect(token.end, source.length);
      expect(token.requiresProtection, isTrue);
    }
  });
  test(
    'empty namespace attribute names retain foreign namespace case semantics',
    () {
      final document = html.parse(
        '<style>svg[|viewBox]{font-weight:bold}svg[|viewbox]{font-style:italic}</style><svg viewBox="0 0 10 10"></svg>',
      );
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.querySelector('svg')],
        {'font-weight': 'bold'},
      );
    },
  );
  test('empty prefix cannot erase whitespace or join names and unknown namespaces stay unassessed', () {
    for (final field in [
      '[| data-x]',
      '[|/**/ data-x]',
      '[|data-/**/x]',
      '[||data-x]',
      '[|]',
      '[|data-x z]',
      '[|data-x=Word z]',
    ]) {
      expect(parseFlowCssAttributeValue(field, 0), isNull, reason: field);
      for (final selector in ['p$field', 'p:not($field)']) {
        expect(
          flowCssSupportsSelector(selector),
          isNot(isTrue),
          reason: selector,
        );
        final document = html.parse(
          '<style>$selector{font-weight:bold}</style><p data-x="Word">Alpha</p>',
        );
        expect(
          resolveFlowCss(document, properties: {'font-weight'}),
          isEmpty,
          reason: selector,
        );
      }
    }
    for (final field in ['[other|href]', '[prefix|href]']) {
      expect(flowCssSupportsSelector(field), isNull, reason: field);
    }
  });
}
