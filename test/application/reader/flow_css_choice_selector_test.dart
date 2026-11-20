import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

const body =
    '<section id="container"><p id="a" class="note" lang="en">Alpha</p><p id="b" class="note" lang="fr">Beta</p><p id="c"></p></section>';
List<String> matches(String selector) {
  final document = html.parse(
    '<style>$selector{font-weight:bold}</style>$body',
  );
  final styles = resolveFlowCss(document, properties: {'font-weight'});
  return [
    for (final p in document.querySelectorAll('p'))
      if (styles[p]?['font-weight'] == 'bold') p.id,
  ];
}

Iterable<String> roundTrips(String source) sync* {
  yield source;
  final sheet = parseFlowCssStyleSheet(source);
  for (final node in [sheet, sheet.clone()]) {
    final printer = FlowCssPrinter();
    node.visit(printer);
    yield printer.toString();
  }
}

void main() {
  for (final name in ['is', 'where']) {
    test(
      '$name uses complete relationships and correct argument specificity',
      () {
        for (final (argument, ids, weight)
            in <(String, List<String>, List<int>)>[
              ('section p.note', ['a', 'b'], [0, 0, 1, 3]),
              ('section > p:first-child', ['a'], [0, 0, 1, 3]),
              ('p + p', ['b', 'c'], [0, 0, 0, 3]),
              ('p ~ p[lang=fr]', ['b'], [0, 0, 1, 3]),
              ('*|section > *|p.note', ['a', 'b'], [0, 0, 1, 3]),
              ('body section p:empty', ['c'], [0, 0, 1, 4]),
              ('p.note + p.note,#missing', ['b'], [0, 1, 0, 1]),
            ]) {
          final selector = 'p:$name($argument)';
          expect(flowCssSupportsSelector(selector), isTrue, reason: selector);
          expect(matches(selector), ids, reason: selector);
          final rule =
              parseFlowCssStyleSheet('$selector{font-weight:bold}')
                      .topLevels
                      .single
                  as css.RuleSet;
          expect(
            flowCssSelectorSpecificity(rule.selectorGroup!.selectors.single),
            name == 'where' ? [0, 0, 0, 1] : weight,
            reason: selector,
          );
        }
      },
    );
  }

  test('forgiving matching never turns discarded or empty arguments into supported selector queries', () {
    for (final selector in [
      'p:is(p,:future)',
      'p:is(p,#missing:future)',
      'p:is(p,,.note)',
      'p:is(p,::before)',
      'p:where(p,:future)',
    ]) {
      expect(matches(selector), ['a', 'b', 'c'], reason: selector);
      expect(flowCssSupportsSelector(selector), isFalse);
      expect(
        flowCssSupportsApplies(
          'not selector($selector)',
          supportsDeclaration: (_, _) => false,
        ),
        isTrue,
      );
    }
    for (final selector in [
      ':is()',
      ':where()',
      'p:is(:future)',
      'p:where(::before)',
      'p:is(p,:where(.note))',
      ':not(:is(.note))',
      ':where(:not(.note),p)',
      'p:is(p)garbage',
    ]) {
      expect(matches(selector), isEmpty, reason: selector);
      expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
    }
    expect(matches('p:is(.note):not([lang=fr])'), ['a']);
    expect(matches('p:is(.note),:future'), isEmpty);
  });

  test('argument weights and escaped commented names survive printing cloning and actual cascade', () {
    const selector =
        r'p:/* head */\69 s(*|section/**/>/**/p.n\6f te[|lang=fr s],#missing)';
    const source =
        '$selector{font-weight:700}p.note{font-weight:400}p:WH\\45 RE(.note,#missing){font-style:italic}p{font-style:normal}p:is(.note,#missing:future){text-decoration-line:underline}p.note{text-decoration-line:overline}';
    for (final cssText in roundTrips(source)) {
      expect(cssText, isNot(contains(':x(')));
      final document = html.parse('<style>$cssText</style>$body');
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style', 'text-decoration-line'},
      );
      expect(styles[document.getElementById('b')], {
        'font-weight': '700',
        'font-style': 'normal',
        'text-decoration-line': 'overline',
      }, reason: cssText);
      expect(styles[document.getElementById('a')]?['font-weight'], '400');
    }
    expect(flowCssSupportsSelector(selector), isTrue);
    final withComma = html.parse(
      r'''<style>p:is([data-key="a,b"],#missing){font-weight:bold}</style><p data-key="a,b">Text</p>''',
    );
    expect(
      resolveFlowCss(withComma, properties: {'font-weight'})[withComma
          .querySelector('p')],
      {'font-weight': 'bold'},
    );
  });

  test('positive relationships backtrack and work exhaustion discards earlier matches', () {
    final document = html.parse(
      '<style>p:is(.a > .b p){font-weight:bold}</style><div class="a"><div class="b"><div><div class="b"><p>Text</p></div></div></div></div>',
    );
    expect(
      resolveFlowCss(document, properties: {'font-weight'})[document
          .querySelector('p')],
      {'font-weight': 'bold'},
    );
    final stress = html.parse(
      '<style>p:is(.missing p,.note){font-weight:bold}</style>',
    );
    var parent = stress.body!;
    for (var i = 0; i < 256; i++) {
      final child = stress.createElement('div');
      parent.nodes.add(child);
      parent = child;
    }
    for (var i = 0; i < 2; i++) {
      parent.nodes.add(stress.createElement('p')..classes.add('note'));
    }
    expect(resolveFlowCss(stress, properties: {'font-weight'}), hasLength(2));
    for (var i = 2; i < 1200; i++) {
      parent.nodes.add(stress.createElement('p')..classes.add('note'));
    }
    expect(resolveFlowCss(stress, properties: {'font-weight'}), isEmpty);
  });

  test('query argument and match budgets include all members without namespace guesses', () {
    final query = 'p:is(${List.filled(129, '.a.b').join(',')})';
    expect(flowCssSupportsSelector(query), isNull);
    expect(
      flowCssSupportsApplies(
        'not selector($query)',
        supportsDeclaration: (_, _) => false,
      ),
      isFalse,
    );
    final document = html.parse(
      '<style>$query{font-weight:bold}</style><p class="a b c">Text</p>',
    );
    expect(resolveFlowCss(document, properties: {'font-weight'}), hasLength(1));
    document.querySelector('style')!.text =
        'p:is(${List.filled(1365, '.a.b.c').join(',')}){font-weight:bold}';
    expect(resolveFlowCss(document, properties: {'font-weight'}), isEmpty);
    expect(flowCssSupportsSelector('p:is(p,prefix|p)'), isNull);
    expect(
      flowCssSupportsApplies(
        'not selector(p:is(p,prefix|p))',
        supportsDeclaration: (_, _) => false,
      ),
      isFalse,
    );
    expect(matches('p:is(p,prefix|p)'), isEmpty);
  });
}
