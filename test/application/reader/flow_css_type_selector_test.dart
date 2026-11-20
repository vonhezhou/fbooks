import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (type, tag, matches) in <(String, String, bool)>[
    (r'\70', 'p', true),
    (r'\50', 'p', true),
    (r'\000070', 'p', true),
    (r'di\76', 'div', true),
    (r'\73 ection', 'section', true),
    (r'x\-tag', 'x-tag', true),
    (r'x\:y', 'x:y', true),
    (r'my\c4', 'myÄ', true),
    (r'my\e4', 'myÄ', false),
    (r'\2a', 'p', false),
    (r'\7c', 'p', false),
    (r'\31 23', 'p', false),
    (r'\0', 'p', false),
    (r'\d800', 'p', false),
    (r'\110000', 'p', false),
    (r'\5c 70', 'p', false),
    (r'\1f600', 'p', false),
    (r'p\2e note', 'p', false),
    (r'p\3a root', 'p', false),
    (r'p\23 id', 'p', false),
  ]) {
    for (final negated in [false, true]) {
      test('type identifier identity, negated=$negated: $type', () {
        final selector = negated
            ? '.target:not(/* before */$type/* after */)'
            : '$type/**/.target';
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
            '<style>$css</style><$tag class="target">Body</$tag>',
          );
          final target = document.querySelector('.target')!;
          final styles = resolveFlowCss(document, properties: {'font-weight'});
          expect(
            styles[target]?['font-weight'],
            matches != negated ? 'bold' : null,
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

  test('foreign element type names keep exact case', () {
    for (final (type, matches) in [(r'\49 tem', true), (r'\69 tem', false)]) {
      final document = html.parse(
        '<style>$type.target{font-weight:bold}</style><section id="parent"></section>',
      );
      final target = document.createElementNS('urn:foreign', 'Item');
      target.attributes['class'] = 'target';
      document.getElementById('parent')!.nodes.add(target);
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight'},
        )[target]?['font-weight'],
        matches ? 'bold' : null,
      );
    }
  });

  test(
    'HTML type comparison folds source while preserving constructed DOM names',
    () {
      final document = html.parse(
        r'<style>\70.target{font-weight:bold}</style><section id="parent"></section>',
      );
      final target = document.createElementNS(
        'http://www.w3.org/1999/xhtml',
        'P',
      );
      target.attributes['class'] = 'target';
      document.getElementById('parent')!.nodes.add(target);
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight'},
        )[target]?['font-weight'],
        isNull,
      );
    },
  );

  test('escaped types cannot activate namespace combinations', () {
    for (final selector in [r'prefix|\70', r'prefix|\70:not(.blocked)']) {
      expect(flowCssSupportsSelector(selector), isNull);
      final document = html.parse(
        '<style>$selector{font-weight:bold}*|p{font-style:italic}</style><p>Body</p>',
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

  test('bad type shapes and other escaped pseudo keywords stay inactive', () {
    for (final condition in [
      r'\',
      '123',
      'p/**/div',
      'p(x)',
      r'\70(foo)',
      r':\68 over',
      '${String.fromCharCode(92)}\np',
    ]) {
      for (final selector in [condition, '.target:not($condition)']) {
        expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
        final source = '$selector{font-weight:bold}';
        final printer = FlowCssPrinter();
        parseFlowCssStyleSheet(source).visit(printer);
        for (final css in [source, printer.toString()]) {
          final document = html.parse(
            '<style>$css</style><p class="target">Body</p>',
          );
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
