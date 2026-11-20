import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final name in [r'n\6f t', r'\6e ot', r'NO\54', '\\00006e\r\not']) {
    for (final (argument, ids, specificity)
        in <(String, List<String>, List<int>)>[
          (r'.\73 kip', ['b', 'c'], [0, 0, 1, 1]),
          (r'#\61', ['b', 'c'], [0, 1, 0, 1]),
          (r'\70', [], [0, 0, 0, 2]),
          ('*', [], [0, 0, 0, 1]),
          (r'[data-\78/**/^/**/="\57 ORD" \69]', ['b', 'c'], [0, 0, 1, 1]),
          (r':\65 mpty', ['a', 'b'], [0, 0, 1, 1]),
          (r':nth-\63 hild(2\6e/**/+1)', ['b'], [0, 0, 1, 1]),
        ]) {
      test('escaped negation header $name with $argument', () {
        final selector = 'p/**/:$name(/* before ) */$argument/* after */)';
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
            '<style>$candidate</style><section><p id="a" class="skip" data-x="word">Alpha</p><p id="b">Beta</p><p id="c"><!--empty--></p></section>',
          );
          final styles = resolveFlowCss(document, properties: {'font-weight'});
          expect(
            [
              for (final p in document.querySelectorAll('p'))
                if (styles[p]?['font-weight'] == 'bold') p.id,
            ],
            ids,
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
          specificity,
        );
      });
    }
  }
  test('escaped negation never repairs unknown names or damaged argument structure', () {
    for (final selector in [
      r'p:n\6f t/**/(.skip)',
      r'p:n\6f t (.skip)',
      r'p: /**/n\6f t(.skip)',
      r'p:n/**/ot(.skip)',
      r'p:n\6f tx(.skip)',
      r'p:n\0 t(.skip)',
      r'p:n\5c 6f t(.skip)',
      r'p::n\6f t(.skip)',
      'p:nоt(.skip)',
      r'p:n\6f t(:hover)',
      r'p:n\6f t(:n\6f t(.skip))',
      r'p:n\6f t(.skip,,.other)',
      r'p:n\6f t(.skip > > .other)',
      r'p:n\6f t(. skip)',
      r'p:n\6f t(# a)',
      r'p:n\6f t(: empty)',
      r'p:n\6f t()',
      r'p:n\6f t(.skip',
      r'p:n\6f t(.skip))',
    ]) {
      expect(
        flowCssSupportsSelector(selector),
        isNot(isTrue),
        reason: selector,
      );
      final source = '$selector{font-weight:bold}';
      final printer = FlowCssPrinter();
      parseFlowCssStyleSheet(source).visit(printer);
      for (final candidate in [source, printer.toString()]) {
        final document = html.parse('<style>$candidate</style><p>Alpha</p>');
        expect(
          resolveFlowCss(document, properties: {'font-weight'}),
          isEmpty,
          reason: candidate,
        );
      }
    }
  });
}
