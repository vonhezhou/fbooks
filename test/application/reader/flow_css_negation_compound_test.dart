import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

const _body =
    '<section><p id="a" class="note" lang="en" data-x="x,#fake.fake">Alpha</p><p id="b" class="note" lang="fr">Beta</p><p id="c"><!--empty--></p></section>';
void main() {
  for (final (argument, ids, weight) in <(String, List<String>, List<int>)>[
    ('p.note', ['c'], [0, 0, 1, 2]),
    ('span.note', ['a', 'b', 'c'], [0, 0, 1, 2]),
    ('.note[lang=en]', ['b', 'c'], [0, 0, 2, 1]),
    ('#a.note', ['b', 'c'], [0, 1, 1, 1]),
    ('#missing.note', ['a', 'b', 'c'], [0, 1, 1, 1]),
    ('[lang=en][id=a]', ['b', 'c'], [0, 0, 2, 1]),
    ('*|p.note', ['c'], [0, 0, 1, 2]),
    ('|p.note', ['a', 'b', 'c'], [0, 0, 1, 2]),
    ('.note:empty', ['a', 'b', 'c'], [0, 0, 2, 1]),
    ('.note:nth-child(odd)', ['b', 'c'], [0, 0, 2, 1]),
    ('.note:nth-last-child(2)', ['a', 'c'], [0, 0, 2, 1]),
    ('[lang^=EN i]:first-child', ['b', 'c'], [0, 0, 2, 1]),
    (r'.n\6f te[|LANG=FR s]', ['a', 'b', 'c'], [0, 0, 2, 1]),
    ('.note[|LANG=FR]', ['a', 'c'], [0, 0, 2, 1]),
    ('.note[*|lang=EN i]', ['b', 'c'], [0, 0, 2, 1]),
    ('.note/**/[lang=en]', ['b', 'c'], [0, 0, 2, 1]),
    ('p/**/.note', ['c'], [0, 0, 1, 2]),
    (r'.note:nth-\63 hild(2\6e/**/+1)[lang=en]', ['b', 'c'], [0, 0, 3, 1]),
    ('.note,[lang=en]', ['c'], [0, 0, 1, 1]),
    ('.missing,#a', ['b', 'c'], [0, 1, 0, 1]),
    ('p.note,#missing', ['c'], [0, 1, 0, 1]),
    ('p.note,[lang=fr].missing', ['c'], [0, 0, 2, 1]),
    (':empty,.missing', ['a', 'b'], [0, 0, 1, 1]),
    ('*,#missing', [], [0, 1, 0, 1]),
    (r'.n\6f te[|lang=en s],\73 pan#x', ['b', 'c'], [0, 1, 0, 2]),
    ('[data-x="x,#fake.fake"],#missing', ['b', 'c'], [0, 1, 0, 1]),
    ('.note/* fake , */ , /* before */#missing', ['c'], [0, 1, 0, 1]),
  ]) {
    for (final comments in [false, true]) {
      test('negated compound list $argument comments=$comments', () {
        final selector = comments
            ? 'p:/* head \\70 */n\\6f t(/* before */$argument/* after */)'
            : 'p:not($argument)';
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
          final document = html.parse('<style>$candidate</style>$_body');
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
          weight,
        );
      });
    }
  }
  test('list specificity uses the maximum member even when that member never matches', () {
    final document = html.parse(
      '<style>p:not(p.other,#missing){font-weight:bold}p.note{font-weight:normal}p:not(p.other,.missing.missing){font-style:italic}p.note{font-style:normal}</style><p class="note">Alpha</p>',
    );
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      )[document.querySelector('p')],
      {'font-weight': 'bold', 'font-style': 'italic'},
    );
  });
  test('negation lists are unforgiving and preserve damaged relations or nested conditions', () {
    for (final argument in [
      '.note,',
      ',.note',
      '.note,,#missing',
      '.note,:hover',
      '.note,:unknown',
      '.note,:not(.x)',
      '.note || .other',
      '.note > > .other',
      '.note + + .other',
      '.note ~ ~ .other',
      '> p',
      'p*',
      '.a..b',
      '*|',
    ]) {
      final selector = 'p:not($argument)';
      expect(
        flowCssSupportsSelector(selector),
        isNot(isTrue),
        reason: selector,
      );
      final source = '$selector{font-weight:bold}';
      final sheet = parseFlowCssStyleSheet(source);
      final printer = FlowCssPrinter();
      sheet.visit(printer);
      final clone = FlowCssPrinter();
      sheet.clone().visit(clone);
      for (final candidate in [source, printer.toString(), clone.toString()]) {
        final document = html.parse('<style>$candidate</style>$_body');
        expect(
          resolveFlowCss(document, properties: {'font-weight'}),
          isEmpty,
          reason: candidate,
        );
      }
    }
  });
  test('query budgets include every argument atom', () {
    expect(flowCssSupportsSelector('p:not(${'.x' * 254})'), isTrue);
    expect(flowCssSupportsSelector('p:not(${'.x' * 255})'), isNull);
    expect(
      flowCssSupportsSelector('p:not(${List.filled(255, '.x').join(',')})'),
      isNull,
    );
  });
  test('later list budget failure never returns earlier matches or inverts unknown work', () {
    final document = html.parse(
      '<style>p:not(.missing,[data-x=hit]){font-weight:bold}</style><p data-x="miss">Alpha</p><p>Beta</p>',
    );
    document.querySelectorAll('p')[1].attributes['data-x'] = 'x' * 1048576;
    expect(resolveFlowCss(document, properties: {'font-weight'}), isEmpty);
  });
  test(
    'deep unsupported nesting is rejected with bounded parser recursion',
    () {
      var argument = '.note';
      for (var i = 0; i < 400; i++) {
        argument = ':not($argument)';
      }
      expect(flowCssSupportsSelector('p$argument'), isFalse);
      final document = html.parse(
        '<style>p$argument{font-weight:bold}</style>$_body',
      );
      expect(resolveFlowCss(document, properties: {'font-weight'}), isEmpty);
    },
  );
}
