import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (atom, value, matches) in <(String, String, bool)>[
    (r'.\6e ote', 'note', true),
    (r'.foo\.bar', 'foo.bar', true),
    (r'.\31 23', '123', true),
    (r'.\00003123', '123', true),
    (r'.-\31', '-1', true),
    (r'.\#fake', '#fake', true),
    (r'.\[data\]', '[data]', true),
    (r'.\1f600', '😀', true),
    (r'.\c4', 'Ä', true),
    (r'.two\ words', 'two words', false),
    (r'.foo\9 bar', 'foo\tbar', false),
    (r'.two\a0 words', 'two\u00a0words', true),
    (r'.prefix\\tail', r'prefix\tail', true),
    (r'#\31 23', '123', true),
    (r'#two\ words', 'two words', true),
    (r'#foo\.bar', 'foo.bar', true),
    (r'#\#fake', '#fake', true),
    (r'#\5b x\5d ', '[x]', true),
    (r'#\3a nth-child\(odd\)', ':nth-child(odd)', true),
    (r'#x\20 y', 'x y', true),
    (r'#\0 ', '\uFFFD', true),
    (r'#\d800 ', '\uFFFD', true),
    (r'#\110000 ', '\uFFFD', true),
    (r'#\5c 31', r'\31', true),
    (r'#\1f600 ', '😀', true),
  ]) {
    for (final negated in [false, true]) {
      test('identifier selector identity, negated=$negated: $atom', () {
        final selector = negated ? 'p/**/:not($atom)' : 'p/**/$atom';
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
            '<style>$css</style><p>Alpha</p><p>Beta</p>',
          );
          final elements = document.querySelectorAll('p');
          final a = elements[0], b = elements[1];
          a.attributes[atom.startsWith('#') ? 'id' : 'class'] = value;
          final styles = resolveFlowCss(document, properties: {'font-weight'});
          expect(
            styles[a]?['font-weight'],
            matches != negated ? 'bold' : null,
            reason: css,
          );
          expect(
            styles[b]?['font-weight'],
            negated ? 'bold' : null,
            reason: css,
          );
        }
      });
    }
  }

  test('class and ID values remain case-sensitive without Unicode folding', () {
    for (final marker in ['.', '#']) {
      final document = html.parse(
        '<style>p$marker${r'\41'}{font-weight:bold}</style><p id="A" class="A">Alpha</p><p id="a" class="a">Beta</p>',
      );
      final styles = resolveFlowCss(document, properties: {'font-weight'});
      expect(styles[document.getElementById('A')]?['font-weight'], 'bold');
      expect(styles[document.getElementById('a')], isNull);
    }
  });

  test('escaped punctuation contributes one AST identity and composes with other atoms', () {
    const source =
        r'p.\23 fake#\31 23[data-x=WORD i]:nth-child(odd){font-weight:bold}';
    final sheet = parseFlowCssStyleSheet(source);
    final rule = sheet.topLevels.single as css.RuleSet;
    final selector = rule.selectorGroup!.selectors.single;
    expect(flowCssSelectorText(selector), isNotNull);
    expect(flowCssSelectorSpecificity(rule.selectorGroup!.selectors.single), [
      0,
      1,
      3,
      1,
    ]);
    final printer = FlowCssPrinter();
    sheet.visit(printer);
    for (final css in [source, printer.toString()]) {
      final document = html.parse(
        '<style>$css</style><p id="123" class="#fake" data-x="word">Alpha</p><p id="other" class="#fake" data-x="word">Beta</p>',
      );
      final styles = resolveFlowCss(document, properties: {'font-weight'});
      expect(
        styles[document.querySelectorAll('p')[0]]?['font-weight'],
        'bold',
        reason: css,
      );
      expect(styles[document.querySelectorAll('p')[1]], isNull);
    }
  });

  test('escaped identifier namespace combinations stay outside the controlled query', () {
    for (final selector in [r'*|p.\6e ote', r'*|p:not(.\6e ote)']) {
      expect(flowCssSupportsSelector(selector), isNull);
      final document = html.parse(
        '<style>$selector{font-weight:bold}*|p{font-style:italic}</style><p class="note">Body</p>',
      );
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.querySelector('p')],
        {'font-style': 'italic'},
      );
    }
  });

  test(
    'invalid names and deferred node syntax stay inactive after printing',
    () {
      for (final atom in [
        r'.foo\',
        r'#\',
        '.123',
        '#123',
        '. foo',
        '# a',
        '.fo/**/o',
        '.foo:hover',
        r'\70.note',
      ]) {
        for (final selector in ['p$atom', 'p:not($atom)']) {
          expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
          final source = '$selector{font-weight:bold}';
          final printer = FlowCssPrinter();
          parseFlowCssStyleSheet(source).visit(printer);
          for (final css in [source, printer.toString()]) {
            final document = html.parse(
              '<style>$css</style><p id="123" class="123 foo">Body</p>',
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
