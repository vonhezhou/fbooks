import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

void main() {
  test('document scope uses the first actual element, independent of tag or namespace', () {
    final document = dom.Document();
    final root = document.createElementNS('urn:book', 'Book');
    root.append(dom.Element.tag('style')..text = ':scope{font-weight:bold}');
    root.append(dom.Element.tag('html'));
    document.nodes.addAll([
      dom.Comment('before'),
      root,
      dom.Element.tag('aside'),
    ]);
    expect(resolveFlowCss(document, properties: {'font-weight'}).keys, [root]);
  });

  test('scope relations and negation retain the document reference through printing and cloning', () {
    const source = r'''
      @supports selector(:scope > body p:not(:scope > body > p)) {
        :/**/sc\6f pe > body p:not(:scope > body > p){font-weight:bold}
      }
      :scope:not(:root){font-style:italic}
      body:scope p{font-style:italic}
    ''';
    final sheet = parseFlowCssStyleSheet(source);
    final printed = FlowCssPrinter();
    sheet.visit(printed);
    final cloned = FlowCssPrinter();
    sheet.clone().visit(cloned);
    for (final css in [source, printed.toString(), cloned.toString()]) {
      final document = html.parse(
        '<style>$css</style><p id="direct">Direct</p><section><p id="nested">Nested</p></section>',
      );
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles.keys.map((e) => e.id), ['nested'], reason: css);
      expect(styles.values.single, {'font-weight': 'bold'});
    }
  });

  test(
    'scope has pseudo class specificity in ordinary and negated selectors',
    () {
      final document = html.parse('''<style>
      :scope{font-weight:bold}html{font-weight:normal}
      :scope > body p{font-style:italic}html > body p{font-style:normal}
      p:not(:scope){text-decoration-line:underline}p{ text-decoration-line:none }
    </style><p>Text</p>''');
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style', 'text-decoration-line'},
      );
      expect(styles[document.documentElement]?['font-weight'], 'bold');
      expect(styles[document.querySelector('p')], {
        'font-style': 'italic',
        'text-decoration-line': 'underline',
      });
    },
  );

  test('scope capability accepts exact tokens and rejects function or damaged identities', () {
    for (final selector in [
      ':scope',
      ':SCOPE',
      r':\73 cope',
      ':/**/scope',
      'p:not(:scope)',
    ]) {
      expect(flowCssSupportsSelector(selector), isTrue, reason: selector);
    }
    for (final selector in [
      ':scope()',
      ':scope(p)',
      ':sc/**/ope',
      ': scope',
      ':scopé',
      ':scope:hover',
    ]) {
      expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
      final document = html.parse(
        '<style>$selector{font-weight:bold}</style><p>Text</p>',
      );
      expect(
        resolveFlowCss(document, properties: {'font-weight'}),
        isEmpty,
        reason: selector,
      );
    }
  });
}
