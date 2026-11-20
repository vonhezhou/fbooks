import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

const _body =
    '<section>Text<!--before--><p id="a">Alpha</p><span>Span</span><p id="b">Beta</p><p id="c"><!--empty--></p></section><section><p id="d">Only</p></section><section><p id="e"> </p></section>';

void main() {
  for (final (keyword, ids) in <(String, List<String>)>[
    (r'\72 oot', []),
    (r'\65 mpty', ['c']),
    (r'f\69 rst-child', ['a', 'd', 'e']),
    (r'last-\63 hild', ['c', 'd', 'e']),
    (r'only-\63 hild', ['d', 'e']),
    (r'first-of-\74 ype', ['a', 'd', 'e']),
    (r'last-of-\74 ype', ['c', 'd', 'e']),
    (r'only-of-\74 ype', ['d', 'e']),
    (r'FIRST-\43 HILD', ['a', 'd', 'e']),
  ]) {
    for (final negated in [false, true]) {
      test('structural keyword identity, negated=$negated: $keyword', () {
        final condition = ':$keyword';
        final selector = negated
            ? 'p/**/:not(/* before */$condition/* after */)'
            : 'p/**/$condition';
        expect(flowCssSupportsSelector(selector), isTrue, reason: selector);
        final expected = negated
            ? [
                'a',
                'b',
                'c',
                'd',
                'e',
              ].where((id) => !ids.contains(id)).toList()
            : ids;
        final source =
            '@supports selector($selector) {$selector{font-weight:bold}}';
        final sheet = parseFlowCssStyleSheet(source);
        final printer = FlowCssPrinter();
        sheet.visit(printer);
        final clone = FlowCssPrinter();
        sheet.clone().visit(clone);
        for (final css in [source, printer.toString(), clone.toString()]) {
          final document = html.parse('<style>$css</style>$_body');
          final styles = resolveFlowCss(document, properties: {'font-weight'});
          expect(
            [
              for (final p in document.querySelectorAll('p'))
                if (styles[p]?['font-weight'] == 'bold') p.id,
            ],
            expected,
            reason: css,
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

  test('escaped root matches only the actual document element', () {
    final document = html.parse(
      r'<style>:\72 oot{font-weight:bold}p{font-style:italic}</style><p>Body</p>',
    );
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.querySelector('html')], {'font-weight': 'bold'});
    expect(styles[document.querySelector('body')], isNull);
    expect(styles[document.querySelector('p')], {'font-style': 'italic'});
  });

  test('unknown or broken keyword tokens never invert into all-match', () {
    for (final condition in [
      r':\68 over',
      r':\75 nknown',
      r':\72 oot()',
      r'::\72 oot',
      r':\0 oot',
      r':r\5c 6f ot',
      r': /**/\72 oot',
      r':f\69 rst-/**/child',
      ':first-chİld',
    ]) {
      for (final selector in ['p$condition', 'p:not($condition)']) {
        expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
        final source = '$selector{font-weight:bold}';
        final printer = FlowCssPrinter();
        parseFlowCssStyleSheet(source).visit(printer);
        for (final css in [source, printer.toString()]) {
          final document = html.parse('<style>$css</style>$_body');
          expect(
            resolveFlowCss(document, properties: {'font-weight'}),
            isEmpty,
            reason: css,
          );
        }
      }
    }
  });
}
