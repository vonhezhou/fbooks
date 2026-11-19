import 'package:fbooks/application/reader/flow_css.dart';
import 'package:html/parser.dart' as html;
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final author in [
    '',
    '*{text-align:left}',
    '#a{text-align:left!important}',
  ]) {
    test('attribute hint overrides UA and yields to author: $author', () {
      final doc = html.parse(
        '<style>$author</style><p id="a" align="right">A</p>',
      );
      final styles = resolveFlowCss(
        doc,
        properties: const {'text-align'},
        userAgentDeclarations: (_) => const {'text-align': 'center'},
        presentationalHints: (element) => {
          'text-align': ?element.attributes['align'],
        },
      );
      expect(
        styles[doc.querySelector('#a')]!['text-align'],
        author.isEmpty ? 'right' : 'left',
      );
    });
  }
  test(
    'invalid hints use the same declaration filter and do not suppress UA',
    () {
      final doc = html.parse('<p align="bogus">A</p>');
      final styles = resolveFlowCss(
        doc,
        properties: const {'text-align'},
        userAgentDeclarations: (_) => const {'text-align': 'center'},
        presentationalHints: (element) => {
          'text-align': ?element.attributes['align'],
          'ignored': 'value',
        },
        expandDeclaration: (property, value) =>
            const {'left', 'right', 'center'}.contains(value)
            ? {property: value}
            : const {},
      );
      expect(styles[doc.querySelector('p')], {'text-align': 'center'});
    },
  );
  test('inline author declaration overrides hint after canonicalization', () {
    final doc = html.parse('<p align="RIGHT" style="text-align:left">A</p>');
    final styles = resolveFlowCssDeclarations(
      doc,
      properties: const {'alignment'},
      canonicalProperty: (_, property) =>
          property == 'text-align' ? 'alignment' : property,
      presentationalHints: (element) => {
        'text-align': ?element.attributes['align'],
      },
      expandDeclaration: (property, value) => {property: value.toLowerCase()},
    );
    expect(styles[doc.querySelector('p')]!['alignment']!.value, 'left');
  });
}
