import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

const _body =
    '<section id="container">Before<!--before--><p id="a" class="note" lang="en">Alpha</p>Between<p id="b" class="note" lang="fr">Beta</p><!--middle--><p id="c"><!--empty--></p></section>';
void main() {
  for (final (argument, ids, weight) in <(String, List<String>, List<int>)>[
    ('section p.note', ['c'], [0, 0, 1, 3]),
    ('section > p:first-child', ['b', 'c'], [0, 0, 1, 3]),
    ('p + p', ['a'], [0, 0, 0, 3]),
    ('p ~ p[lang=fr]', ['a', 'c'], [0, 0, 1, 3]),
    ('section > p[lang=FR s]', ['a', 'b', 'c'], [0, 0, 1, 3]),
    ('section > p[lang=FR]', ['a', 'c'], [0, 0, 1, 3]),
    ('*|section > *|p.note', ['c'], [0, 0, 1, 3]),
    ('body section p:empty', ['a', 'b'], [0, 0, 1, 4]),
    ('section > p:nth-child(2)', ['a', 'c'], [0, 0, 1, 3]),
    ('p.note + p.note,#missing', ['a', 'c'], [0, 1, 0, 1]),
    ('#container > p.note', ['c'], [0, 1, 1, 2]),
    (r'\73 ection > p[|LANG=fr s]', ['a', 'c'], [0, 0, 1, 3]),
  ]) {
    test('negated relationship $argument', () {
      final selector = 'p:not($argument)';
      expect(flowCssSupportsSelector(selector), isTrue);
      final document = html.parse(
        '<style>$selector{font-weight:bold}</style>$_body',
      );
      final styles = resolveFlowCss(document, properties: {'font-weight'});
      expect([
        for (final p in document.querySelectorAll('p'))
          if (styles[p]?['font-weight'] == 'bold') p.id,
      ], ids);
      final rule =
          parseFlowCssStyleSheet('$selector{font-weight:bold}').topLevels.single
              as css.RuleSet;
      expect(
        flowCssSelectorSpecificity(rule.selectorGroup!.selectors.single),
        weight,
      );
    });
  }
  test('complex argument comments and escaped identities survive printing and cloning', () {
    const selector =
        r'p:/* head */n\6f t(*|section/**/>/**/p.n\6f te[|lang=fr s],p/* between */+/* nodes */p[lang=en],#missing)';
    expect(flowCssSupportsSelector(selector), isTrue);
    final source = '@supports selector($selector){$selector{font-weight:bold}}';
    final sheet = parseFlowCssStyleSheet(source);
    final printer = FlowCssPrinter();
    sheet.visit(printer);
    final clone = FlowCssPrinter();
    sheet.clone().visit(clone);
    for (final candidate in [source, printer.toString(), clone.toString()]) {
      final document = html.parse('<style>$candidate</style>$_body');
      final styles = resolveFlowCss(document, properties: {'font-weight'});
      expect(
        [
          for (final p in document.querySelectorAll('p'))
            if (styles[p]?['font-weight'] == 'bold') p.id,
        ],
        ['a', 'c'],
        reason: candidate,
      );
    }
  });
  test(
    'argument relationships backtrack past a closer nonmatching ancestor',
    () {
      final document = html.parse(
        '<style>p:not(.a > .b p){font-weight:bold}p:not(.missing > .b p){font-style:italic}</style><div class="a"><div class="b"><div><div class="b"><p id="target">Alpha</p></div></div></div></div>',
      );
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.getElementById('target')],
        {'font-style': 'italic'},
      );
    },
  );
  test(
    'comment-only gaps stay compound while actual whitespace stays descendant',
    () {
      final document = html.parse(
        '<style>p:not(.a/**/.b){font-weight:bold}p:not(.a/**/ .b){font-style:italic}</style><div class="a"><p class="b">Alpha</p></div>',
      );
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.querySelector('p')],
        {'font-weight': 'bold'},
      );
    },
  );
  test('ancestor search exhaustion discards earlier negation matches', () {
    final document = html.parse(
      '<style>p:not(.missing p){font-weight:bold}</style>',
    );
    var parent = document.body!;
    for (var i = 0; i < 256; i++) {
      final child = document.createElement('div');
      parent.nodes.add(child);
      parent = child;
    }
    for (var i = 0; i < 2; i++) {
      parent.nodes.add(document.createElement('p'));
    }
    expect(resolveFlowCss(document, properties: {'font-weight'}), hasLength(2));
    for (var i = 2; i < 1200; i++) {
      parent.nodes.add(document.createElement('p'));
    }
    expect(resolveFlowCss(document, properties: {'font-weight'}), isEmpty);
  });
  test('unknown members, relative or damaged relationships and nested negation remain inactive', () {
    for (final argument in [
      '.missing,section :hover',
      'section > > p',
      'section + + p',
      'section ~ ~ p',
      'section || p',
      '> p',
      '.a :not(.b) p',
    ]) {
      final selector = 'p:not($argument)';
      expect(
        flowCssSupportsSelector(selector),
        isNot(isTrue),
        reason: selector,
      );
      final document = html.parse(
        '<style>$selector{font-weight:bold}</style>$_body',
      );
      expect(
        resolveFlowCss(document, properties: {'font-weight'}),
        isEmpty,
        reason: selector,
      );
    }
    expect(flowCssSupportsSelector('p:not(prefix|section > p)'), isNull);
  });
}
