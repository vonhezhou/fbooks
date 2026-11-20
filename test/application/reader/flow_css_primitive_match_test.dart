import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

const _htmlNamespace = 'http://www.w3.org/1999/xhtml';
void main() {
  for (final (type, namespace, name, matches)
      in <(String, String, String, bool)>[
        ('p', _htmlNamespace, 'p', true),
        ('P', _htmlNamespace, 'p', true),
        (r'\70', _htmlNamespace, 'p', true),
        ('p', _htmlNamespace, 'P', false),
        ('P', _htmlNamespace, 'P', false),
        (r'\70', _htmlNamespace, 'P', false),
        ('P', 'urn:a', 'P', true),
        ('p', 'urn:a', 'P', false),
        ('P', '', 'p', false),
        ('p', '', 'p', true),
        ('myÄ', _htmlNamespace, 'myÄ', true),
        ('MYÄ', _htmlNamespace, 'myÄ', true),
        ('myä', _htmlNamespace, 'myÄ', false),
        ('myÄ', _htmlNamespace, 'MYÄ', false),
        ('myÄ', 'urn:a', 'myÄ', true),
        ('myä', 'urn:a', 'myÄ', false),
      ]) {
    for (final negated in [false, true]) {
      test(
        'primitive type $type namespace=$namespace name=$name negated=$negated',
        () {
          final selector = negated ? '.target:not($type)' : '$type.target';
          expect(flowCssSupportsSelector(selector), isTrue);
          final source = '$selector{font-weight:bold}';
          final printer = FlowCssPrinter();
          parseFlowCssStyleSheet(source).visit(printer);
          for (final candidate in [source, printer.toString()]) {
            final document = html.parse(
              '<style>$candidate</style><section id="parent"></section>',
            );
            final target = document.createElementNS(namespace, name);
            target.attributes['class'] = 'target';
            document.getElementById('parent')!.nodes.add(target);
            expect(
              resolveFlowCss(
                document,
                properties: {'font-weight'},
              )[target]?['font-weight'],
              matches != negated ? 'bold' : null,
              reason: candidate,
            );
          }
        },
      );
    }
  }
  for (final (selector, classes, matches) in <(String, String, bool)>[
    ('.note', 'other\tnote', true),
    ('.note', 'other\nnote', true),
    ('.note', 'other\rnote', true),
    ('.note', 'other\fnote', true),
    ('.note', 'other note', true),
    ('.note', 'other\u00a0note', false),
    ('.other\u00a0note', 'other\u00a0note', true),
    ('.NOTE', 'note', false),
  ]) {
    test('primitive classes use CSS whitespace: $selector $classes', () {
      final document = html.parse(
        '<style>$selector{font-weight:bold}</style><p>Alpha</p>',
      );
      final target = document.querySelector('p')!;
      target.attributes['class'] = classes;
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight'},
        )[target]?['font-weight'],
        matches ? 'bold' : null,
      );
    });
  }
  test('parsed HTML and SVG retain non-ASCII and adjusted local names', () {
    final document = html.parse(
      '<style>MYÄ{font-weight:bold}linearGradient{font-style:italic}lineargradient{text-decoration-line:underline}</style><MYÄ>Alpha</MYÄ><svg><linearGradient id="gradient"></linearGradient></svg>',
    );
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style', 'text-decoration-line'},
    );
    expect(styles[document.getElementById('gradient')], {
      'font-style': 'italic',
    });
    expect(
      styles.values.where((s) => s['font-weight'] == 'bold'),
      hasLength(1),
    );
  });
  for (final selector in ['p', '.note']) {
    test('plain selector keeps whole-selector work budget: $selector', () {
      final document = html.parse(
        '<style>$selector{font-weight:bold}</style><p class="note">Alpha</p>',
      );
      final large = document.createElementNS('urn:a', 'x' * 1048576);
      if (selector == '.note') {
        large.attributes['class'] = 'x' * 1048576;
      }
      document.body!.nodes.add(large);
      expect(resolveFlowCss(document, properties: {'font-weight'}), isEmpty);
    });
  }
}
