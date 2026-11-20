import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:csslib/visitor.dart' as css;
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (condition, ids) in <(String, List<String>)>[
    ('.skip', ['b', 'c', 'd']),
    (r'.n\6f te', ['a', 'b', 'c', 'd']),
    (' .skip ', ['b', 'c', 'd']),
    ('#a', ['b', 'c', 'd']),
    ('p', []),
    ('span', ['a', 'b', 'c', 'd']),
    ('*', []),
    ('[data-x]', ['c', 'd']),
    ('[data-x=word]', ['a', 'c', 'd']),
    ('[data-x/**/=word]', ['a', 'c', 'd']),
    (r'[data-x=\77 ord]', ['a', 'c', 'd']),
    (r'[data-\78=word]', ['a', 'c', 'd']),
    ('[data-x=WORD i]', ['a', 'c', 'd']),
    ('[data-x=WORD s]', ['a', 'b', 'c', 'd']),
    ('[data-x~=WORD I]', ['c', 'd']),
    (r'[data-x^="\77 ord"]', ['c', 'd']),
    (r'[data-x$="\77 ord" i]', ['c', 'd']),
    (r'[data-x*="\4f R" i]', ['c', 'd']),
    (r'[data-x|="\57 ORD" i]', ['a', 'c', 'd']),
    ('[data-x="a/*b"]', ['a', 'b', 'c', 'd']),
    ('[data-x~=word]', ['c', 'd']),
    ('[data-x^=""]', ['a', 'b', 'c', 'd']),
    (':first-child', ['b', 'd']),
    (':last-child', ['a', 'b']),
    (':only-child', ['a', 'b', 'd']),
    (':first-of-type', ['b']),
    (':last-of-type', ['a']),
    (':only-of-type', ['a', 'b']),
    (':empty', ['a', 'b', 'c']),
    (':root', ['a', 'b', 'c', 'd']),
  ]) {
    for (final comments in [false, true]) {
      test(
        'supported negation inverts one controlled condition, comments=$comments: $condition',
        () {
          final selector = comments
              ? 'p:not(/* before ]#fake.fake */$condition/* after url(probe.png) */)'
              : 'p:not($condition)';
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
              '<style>$css</style><section>Text<!--before--><p id="a" class="skip" data-x="word word">Alpha</p><p id="b" data-x="word">Beta</p><span></span></section><section><p id="c">Only</p></section><section><span></span><p id="d"></p></section>',
            );
            final styles = resolveFlowCss(
              document,
              properties: {'font-weight'},
            );
            expect(
              [
                for (final p in document.querySelectorAll('p'))
                  if (styles[p]?['font-weight'] == 'bold') p.id,
              ],
              ids,
              reason: css,
            );
          }
        },
      );
    }
  }

  test('unknown or damaged arguments cannot invert into all-match', () {
    for (final condition in [
      ':hover',
      '. skip',
      '# a',
      ': empty',
      '. /**/skip',
      '#/**/a',
      '[data-/**/x=word]',
      '.skip/**/p',
      ':unknown',
      ':not(.x)',
      ':nth-child(n+-1)',
      '[data-x=WORD z]',
      '[data-x i]',
      '[data-x=]',
      '[data-x!=word]',
      ':empty()',
      '.a..b',
      'p,,span',
      '&',
      '#123',
      '',
    ]) {
      final selector = 'p:not($condition)';
      expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
      final source = '$selector{font-weight:bold}';
      final sheet = parseFlowCssStyleSheet(source);
      final printer = FlowCssPrinter();
      sheet.visit(printer);
      for (final css in [source, printer.toString()]) {
        final document = html.parse('<style>$css</style><p>Text</p>');
        expect(
          resolveFlowCss(document, properties: {'font-weight'}),
          isEmpty,
          reason: css,
        );
      }
    }
  });

  for (final (selector, weight) in <(String, List<int>)>[
    ('p:not(#a)', [0, 1, 0, 1]),
    ('p:not(.x)', [0, 0, 1, 1]),
    ('p:not(span)', [0, 0, 0, 2]),
    ('p:not(*)', [0, 0, 0, 1]),
    ('p:not(:empty)', [0, 0, 1, 1]),
    ('p:not(:nth-child(odd))', [0, 0, 1, 1]),
    ('p:not([data-x="]#fake.fake"])', [0, 0, 1, 1]),
  ]) {
    test('negation contributes its argument specificity only: $selector', () {
      final rule =
          parseFlowCssStyleSheet('$selector{font-weight:bold}').topLevels.single
              as css.RuleSet;
      expect(
        flowCssSelectorSpecificity(rule.selectorGroup!.selectors.single),
        weight,
      );
      expect(
        flowCssSelectorSpecificity(
          rule.clone().selectorGroup!.selectors.single,
        ),
        weight,
      );
    });
  }

  test(
    'comments cannot split the function token or conceal trailing arguments',
    () {
      for (final selector in [
        'p:not/**/(.skip)',
        'p: /**/not(.skip)',
        'p:not(/* before */.skip > > .other/* after */)',
        'p:not(/* before */.skip,,.other/* after */)',
        'p:not(/* unterminated .skip)',
      ]) {
        expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
        final source = '$selector{font-weight:bold}';
        final printer = FlowCssPrinter();
        parseFlowCssStyleSheet(source).visit(printer);
        for (final css in [source, printer.toString()]) {
          final document = html.parse('<style>$css</style><p>Alpha</p>');
          expect(
            resolveFlowCss(document, properties: {'font-weight'}),
            isEmpty,
            reason: css,
          );
        }
      }
    },
  );

  test('case-insensitive keyword, comment gaps and list members compose', () {
    const source = 'p/**/:NOT(.skip),p:not([data-x]){font-weight:bold}';
    final sheet = parseFlowCssStyleSheet(source);
    final printer = FlowCssPrinter();
    sheet.visit(printer);
    final document = html.parse(
      '<style>${printer.toString()}</style><p id="a" class="skip" data-x="word">Alpha</p><p id="b">Beta</p>',
    );
    final styles = resolveFlowCss(document, properties: {'font-weight'});
    expect(styles[document.getElementById('a')], isNull);
    expect(styles[document.getElementById('b')]?['font-weight'], 'bold');
  });

  test('argument weight participates in the actual cascade without extra pseudo weight', () {
    final document = html.parse(
      '<style>p:not(#missing){font-weight:bold}#a{font-weight:normal}p:not(.missing){font-style:italic}p.note{font-style:normal}</style><p id="a" class="note">Alpha</p><p id="b">Beta</p>',
    );
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.getElementById('a')], {
      'font-weight': 'bold',
      'font-style': 'normal',
    });
    expect(styles[document.getElementById('b')], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
  });
}
