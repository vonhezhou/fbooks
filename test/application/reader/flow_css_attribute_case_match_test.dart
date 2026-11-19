import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

const _body =
    '<section><p id="a" data-x="Word beta">A</p><p id="b" data-x="word BETA">B</p><p id="c" data-x="WORD-b">C</p><p id="d" data-x="word">D</p><p id="e" data-x="İI ÄKß😀Z">E</p><p id="f" data-x="">F</p><p id="g" data-x="s">G</p><p id="h" data-x="-x">H</p><p id="missing">I</p></section>';

void main() {
  for (final (attribute, ids) in <(String, List<String>)>[
    ('[data-x="Word" i]', ['d']),
    ('[data-x=Word I]', ['d']),
    ('[data-x="Word"i]', ['d']),
    ('[data-x="word" s]', ['d']),
    ('[data-x="Word" S]', []),
    ('[data-x="Word"]', []),
    ('[data-x^="WORD" i]', ['a', 'b', 'c', 'd']),
    ('[data-x^="WORD" s]', ['c']),
    ('[data-x\$="BETA" i]', ['a', 'b']),
    ('[data-x\$="BETA" s]', ['b']),
    ('[data-x*="OR" i]', ['a', 'b', 'c', 'd']),
    ('[data-x*="OR" s]', ['c']),
    ('[data-x~="BETA" i]', ['a', 'b']),
    ('[data-x~="BETA" s]', ['b']),
    ('[data-x|="word" i]', ['c', 'd']),
    ('[data-x|="word" s]', ['d']),
    ('[data-x^="" i]', []),
    ('[data-x|="" i]', ['f', 'h']),
    ('[data-x="" i]', ['f']),
    ('[data-x="s"i]', ['g']),
    ('[data-x="İi ÄKß😀z" i]', ['e']),
    ('[data-x="ii äkß😀z" i]', []),
    ('[data-x*="ä" i]', []),
    ('[data-x*="K" i]', ['e']),
    ('[data-x*="k" i]', []),
    ('[data-x*="ss" i]', []),
    ('[data-x*="😀z" i]', ['e']),
    ('[data-x="İI ÄKß😀Z" s]', ['e']),
    ('[data-x="İI ÄKß😀z" s]', []),
  ]) {
    test('attribute case matches and round trips: $attribute', () {
      final selector = 'p/**/$attribute';
      expect(flowCssSupportsSelector(selector), isTrue);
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
          ids,
          reason: css,
        );
      }
    });
  }

  test(
    'case flags compose with nth parameters and retain attribute specificity',
    () {
      const source = '''@counter-style LongName {symbols:"A";}
      p{font-weight:700.0}
      p[data-x^="word" i]:nth-of-type(odd){font-weight:normal}
      p.note{font-weight:900}
    ''';
      final sheet = parseFlowCssStyleSheet(source);
      final printer = FlowCssPrinter();
      sheet.visit(printer);
      final clone = FlowCssPrinter();
      sheet.clone().visit(clone);
      for (final css in [source, printer.toString(), clone.toString()]) {
        final document = html.parse('<style>$css</style>$_body');
        document.getElementById('a')!.classes.add('note');
        final styles = resolveFlowCss(document, properties: {'font-weight'});
        expect(styles[document.getElementById('a')]?['font-weight'], 'normal');
        expect(styles[document.getElementById('c')]?['font-weight'], 'normal');
        expect(styles[document.getElementById('b')]?['font-weight'], '700');
      }
    },
  );

  test('case folding keeps CSS word separators and NBSP boundaries', () {
    final document = html.parse(
      '<style>p[data-x~=BETA i]{font-weight:bold}</style><p id="a" data-x="Word\tbeta">A</p><p id="b" data-x="Word\u00a0beta">B</p>',
    );
    final styles = resolveFlowCss(document, properties: {'font-weight'});
    expect(styles[document.getElementById('a')]?['font-weight'], 'bold');
    expect(styles[document.getElementById('b')], isNull);
  });

  test('unknown modifiers cannot become valid after printing', () {
    for (final attribute in [
      '[data-x="word" u]',
      '[data-x="word" is]',
      '[data-x="word" i s]',
      '[data-x i]',
    ]) {
      expect(flowCssSupportsSelector('p$attribute'), isFalse);
      final source = 'p$attribute{font-weight:bold}';
      final sheet = parseFlowCssStyleSheet(source);
      final printer = FlowCssPrinter();
      sheet.visit(printer);
      for (final css in [source, printer.toString()]) {
        final document = html.parse('<style>$css</style>$_body');
        expect(
          resolveFlowCss(document, properties: {'font-weight'}),
          isEmpty,
          reason: css,
        );
      }
    }
  });
}
