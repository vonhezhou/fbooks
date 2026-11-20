import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;
import 'package:html/dom.dart' as dom;

void main() {
  for (final (field, htmlMatches, otherMatches) in <(String, bool, bool)>[
    ('[viewBox]', true, true),
    ('[viewbox]', true, false),
    ('[viewBox="MiXeD"]', true, true),
    ('[viewbox="MiXeD"]', true, false),
    ('[viewBox^=Mi]', true, true),
    ('[viewBox*=IX i]', true, true),
    (r'[view\42 ox$=ED i]', true, true),
    ('[viewBox~=MiXeD s]', true, true),
    ('[TYPE=word]', true, false),
    ('[TYPE=word i]', true, false),
    ('[type=WORD]', true, false),
    ('[type=WORD i]', true, true),
    ('[type=WORD s]', false, false),
    ('[type=word s]', true, true),
    ('[type^=WO]', true, false),
    (r'[type$=RD]', true, false),
    ('[type*=OR]', true, false),
    ('[type~=WORD]', true, false),
    ('[type|=WORD]', true, false),
    ('[data-x=WORD]', false, false),
    ('[data-x=WORD i]', true, true),
    (r'[my\c4 =yes]', true, true),
    (r'[my\e4 =yes]', false, false),
  ]) {
    for (final negated in [false, true]) {
      test('attribute language case $field negated=$negated', () {
        final selector = negated ? '.target:not($field)' : '.target$field';
        expect(flowCssSupportsSelector(selector), isTrue);
        final source = '$selector{font-weight:bold}';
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
          final document = html.parse(
            '<style>$candidate</style><section id="parent"><p class="target" viewbox="MiXeD" type="word" data-x="word" myÄ="yes">Alpha</p></section>',
          );
          final targets = [
            document.querySelector('p')!,
            document.createElementNS('urn:a', 'item'),
            document.createElementNS('', 'item'),
          ];
          for (final other in targets.skip(1)) {
            other.attributes.addAll({
              'class': 'target',
              'viewBox': 'MiXeD',
              'type': 'word',
              'data-x': 'word',
              'myÄ': 'yes',
            });
            document.getElementById('parent')!.nodes.add(other);
          }
          final styles = resolveFlowCss(document, properties: {'font-weight'});
          for (var i = 0; i < targets.length; i++) {
            final matches = i == 0 ? htmlMatches : otherMatches;
            expect(
              styles[targets[i]]?['font-weight'],
              matches != negated ? 'bold' : null,
              reason: '$candidate namespace=${targets[i].namespaceUri}',
            );
          }
        }
      });
    }
  }

  test('default value folding preserves Unicode and excludes namespaced attributes', () {
    final document = html.parse(
      '<style>p[type=ä]{font-weight:bold}p[type=Ä]{font-style:italic}p[lang]{text-decoration-line:underline}</style><p type="Ä">Alpha</p>',
    );
    final target = document.querySelector('p')!;
    target.attributes[const dom.AttributeName(
          'xml',
          'lang',
          'http://www.w3.org/XML/1998/namespace',
        )] =
        'en';
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style', 'text-decoration-line'},
      )[target],
      {'font-style': 'italic'},
    );
  });
  test(
    'SVG adjusted attribute names retain their case in parsed documents',
    () {
      final document = html.parse(
        '<style>svg[viewBox^="0"]{font-weight:bold}svg[viewbox]{font-style:italic}</style><svg viewBox="0 0 10 10"></svg>',
      );
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.querySelector('svg')],
        {'font-weight': 'bold'},
      );
    },
  );
}
