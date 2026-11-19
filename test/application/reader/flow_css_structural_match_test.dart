import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

void main() {
  for (final (selector, ids) in <(String, List<String>)>[
    (':root', ['root']),
    ('html:ROOT', ['root']),
    (':root > body p:first-of-type', ['a', 'c', 'empty', 'text']),
    ('p:first-of-type', ['a', 'c', 'empty', 'text']),
    ('p:last-of-type', ['b', 'c', 'space', 'text']),
    ('p:only-of-type', ['c', 'text']),
    ('p:FIRST-OF-TYPE', ['a', 'c', 'empty', 'text']),
    ('p/**/:LAST-OF-TYPE', ['b', 'c', 'space', 'text']),
    ('p:first-of-type:last-of-type', ['c', 'text']),
    ('p:empty', ['empty', 'comment']),
    ('p:EMPTY', ['empty', 'comment']),
    ('p:empty + p', ['comment', 'space']),
    ('section > p:only-of-type[data-x~=word]', ['c']),
    ('p:only-of-type + span', ['after']),
    ('p:empty:first-of-type', ['empty']),
  ]) {
    test('structural selector preserves CSS3 DOM meaning: $selector', () {
      expect(flowCssSupportsSelector(selector), isTrue);
      final source =
          '@supports selector($selector) {$selector{font-weight:bold}}';
      final sheet = parseFlowCssStyleSheet(source);
      final printer = FlowCssPrinter();
      sheet.visit(printer);
      final clone = FlowCssPrinter();
      sheet.clone().visit(clone);
      for (final css in [source, printer.toString(), clone.toString()]) {
        final document = html.parse(
          '''<!doctype html><html id="root"><head><style>$css</style></head><body>
          <section>text<!--before--><h2>Heading</h2><p id="a">A</p><span></span><p id="b">B</p></section>
          <section><span>Before</span><p id="c" data-x="yes\tword">C</p><span id="after">After</span></section>
          <section><p id="empty"></p><p id="comment"><!--only--></p><p id="space"> </p></section>
          <section><p id="text">Text<span></span></p></section>
        </body></html>''',
        );
        final styles = resolveFlowCss(document, properties: {'font-weight'});
        expect(
          [
            for (final element in document.querySelectorAll('[id]'))
              if (styles[element]?['font-weight'] == 'bold') element.id,
          ],
          ids,
          reason: css,
        );
      }
    });
  }

  test('empty ignores comments and zero length text but counts elements and whitespace', () {
    final document = html.parse(
      '<style>p:empty{font-weight:bold}</style><p id="a"></p><p id="b"></p><p id="c">\t\n</p><p id="d"><span></span></p>',
    );
    document.getElementById('a')!.nodes.addAll([
      dom.Comment('comment'),
      dom.Text(''),
    ]);
    document.getElementById('b')!.nodes.add(dom.Text('\u00a0'));
    final styles = resolveFlowCss(document, properties: {'font-weight'});
    expect(
      [
        for (final p in document.querySelectorAll('p'))
          if (styles[p]?['font-weight'] == 'bold') p.id,
      ],
      ['a'],
    );
  });

  test('root is the first document element rather than a tag name', () {
    final document = dom.Document();
    final root = dom.Element.tag('article');
    root.append(dom.Element.tag('style')..text = ':root{font-weight:bold}');
    root.append(dom.Element.tag('html'));
    document.nodes.addAll([
      dom.Comment('before'),
      root,
      dom.Element.tag('aside'),
    ]);
    expect(resolveFlowCss(document, properties: {'font-weight'}).keys, [root]);
  });

  test('type siblings compare namespace and local name', () {
    final document = html.parse(
      '<style>*:only-of-type{font-weight:bold}</style><div id="parent"></div>',
    );
    final parent = document.getElementById('parent')!;
    final a = document.createElementNS('urn:a', 'item');
    final b = document.createElementNS('urn:b', 'item');
    final c = document.createElementNS('urn:a', 'other');
    parent.nodes.addAll([a, b, c]);
    var styles = resolveFlowCss(document, properties: {'font-weight'});
    expect([a, b, c].every((e) => styles[e]?['font-weight'] == 'bold'), isTrue);
    final d = document.createElementNS('urn:a', 'item');
    parent.nodes.add(d);
    styles = resolveFlowCss(document, properties: {'font-weight'});
    expect(styles[a], isNull);
    expect(styles[d], isNull);
    expect(styles[b]?['font-weight'], 'bold');
    expect(styles[c]?['font-weight'], 'bold');
  });
}
