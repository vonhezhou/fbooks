import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

List<String> matching(dom.Document document, String selector) {
  document.querySelector('style')!.text = '$selector{font-weight:bold}';
  final styles = resolveFlowCss(document, properties: {'font-weight'});
  return [
    for (final e in styles.keys)
      if (styles[e]?['font-weight'] == 'bold') e.id,
  ];
}

void main() {
  test('link identity uses the element namespace and real href attributes', () {
    final document = html.parse('''<style></style>
      <a id="absent">None</a><a id="empty" href="">Empty</a>
      <a id="fragment" href="#target">Fragment</a><a id="remote" href="https://example.test/book">Remote</a>
      <area id="area" href="#target"><link id="link" href="#target"><div id="div" href="#target">Div</div>
      <svg><a id="svg" href="#target">SVG</a><a id="xlink" xlink:href="#target">XLink</a><a id="svg-absent">None</a><image id="image" href="#target"/></svg>
      <math><mi id="math" href="#target">x</mi></math>''');
    final foreign = document.createElementNS('urn:book', 'a')
      ..id = 'foreign'
      ..attributes['href'] = '#target';
    final fake = document.createElementNS('http://www.w3.org/2000/svg', 'a')
      ..id = 'fake'
      ..attributes['xlink:href'] = '#target';
    final wrongNamespace =
        document.createElementNS('http://www.w3.org/2000/svg', 'a')
          ..id = 'wrong'
          ..attributes[const dom.AttributeName('xlink', 'href', 'urn:other')] =
              '#target';
    document.body!.nodes.addAll([foreign, fake, wrongNamespace]);
    const expected = [
      'empty',
      'fragment',
      'remote',
      'area',
      'svg',
      'xlink',
      'math',
    ];
    expect(matching(document, ':any-link'), expected);
    expect(matching(document, ':link'), expected);
    document.getElementById('empty')!.attributes.remove('href');
    expect(matching(document, ':any-link'), expected.skip(1).toList());
    document.getElementById('absent')!.attributes['href'] = '';
    expect(matching(document, ':link'), ['absent', ...expected.skip(1)]);
  });

  test(
    'private link state composes with logical functions and relationships',
    () {
      final document = html.parse(
        '<style></style><p><a id="linked" href="#target">Link</a><a id="plain">Plain</a></p>',
      );
      expect(matching(document, ':visited'), isEmpty);
      expect(matching(document, 'a:not(:visited)'), ['linked', 'plain']);
      expect(matching(document, 'a:not(:any-link)'), ['plain']);
      expect(matching(document, 'p > :is(:link,#missing):where(a)'), [
        'linked',
      ]);
      expect(matching(document, 'p > a:link + a:not(:link)'), ['plain']);
    },
  );

  test('escaped names keep specificity and actual cascade through clone printing', () {
    const selector = r'a:/* head */\61 ny-l\69 nk';
    const source =
        '$selector{font-weight:700}a{font-weight:400}a:visited{font-weight:900}';
    final sheet = parseFlowCssStyleSheet(source);
    for (final tree in [sheet, sheet.clone()]) {
      final printer = FlowCssPrinter();
      tree.visit(printer);
      final document = html.parse(
        '<style>$printer</style><a id="link" href="#target">Link</a><a id="plain">Plain</a>',
      );
      final styles = resolveFlowCss(document, properties: {'font-weight'});
      expect(styles[document.getElementById('link')]?['font-weight'], '700');
      expect(styles[document.getElementById('plain')]?['font-weight'], '400');
    }
    final rule = sheet.topLevels.first as css.RuleSet;
    expect(flowCssSelectorSpecificity(rule.selectorGroup!.selectors.single), [
      0,
      0,
      1,
      1,
    ]);
    for (final value in [
      selector,
      ':LINK',
      ':visited',
      ':not(:link)',
      ':is(:link,:visited)',
      ':where(:any-link)',
    ]) {
      expect(flowCssSupportsSelector(value), isTrue, reason: value);
    }
    for (final value in [
      ':any-link()',
      ':link(foo)',
      ':visited()',
      ':any-/**/link',
      ':moz-any-link',
      ':hover',
    ]) {
      expect(flowCssSupportsSelector(value), isFalse, reason: value);
    }
  });

  test(
    'link scans share the whole selector work budget without partial results',
    () {
      final document = html.parse(
        '<style></style><a id="first" href="#target">Link</a>',
      );
      document.body!.append(
        document.createElementNS('x' * 1048576, 'a')
          ..attributes['href'] = '#target',
      );
      expect(matching(document, ':any-link'), isEmpty);
      expect(matching(document, ':not(:any-link)'), isEmpty);
    },
  );
}
