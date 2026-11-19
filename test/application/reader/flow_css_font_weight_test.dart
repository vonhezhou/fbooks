import 'package:fbooks/application/reader/flow_css_font_weight.dart';
import 'package:html/parser.dart' as html;
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (var weight = 100; weight <= 900; weight += 100) {
    test('numeric weight $weight inherits without collapsing to bold', () {
      final doc = html.parse(
        '<p style="font-weight:$weight"><span>A</span></p>',
      );
      final values = resolveFlowCssFontWeights(doc);
      expect(values[doc.querySelector('p')], weight);
      expect(values[doc.querySelector('span')], weight);
    });
  }

  for (final (parent, bolder, lighter) in [
    (100, 400, 100),
    (200, 400, 100),
    (300, 400, 100),
    (400, 700, 100),
    (500, 700, 100),
    (600, 900, 400),
    (700, 900, 400),
    (800, 900, 700),
    (900, 900, 700),
  ]) {
    test('relative weights use inherited $parent', () {
      final doc = html.parse(
        '<div style="font-weight:$parent"><span id="b" style="font-weight:bolder">B</span><span id="l" style="font-weight:lighter">L</span></div>',
      );
      final values = resolveFlowCssFontWeights(doc);
      expect(values[doc.querySelector('#b')], bolder);
      expect(values[doc.querySelector('#l')], lighter);
    });
  }

  test(
    'UA heading and emphasis weights yield to explicit normal and inheritance',
    () {
      final doc = html.parse(
        '<h2>Heading<span id="normal" style="font-weight:normal">Normal</span><strong>Heavy</strong></h2><p style="font-weight:500"><b>Bold</b><span id="unset" style="font-weight:unset">Unset</span><span id="initial" style="font-weight:initial">Initial</span><span id="inherit" style="font-weight:inherit">Inherit</span></p>',
      );
      final values = resolveFlowCssFontWeights(doc);
      expect(values[doc.querySelector('h2')], 700);
      expect(values[doc.querySelector('#normal')], 400);
      expect(values[doc.querySelector('strong')], 900);
      expect(values[doc.querySelector('b')], 700);
      expect(values[doc.querySelector('#unset')], 500);
      expect(values[doc.querySelector('#initial')], 400);
      expect(values[doc.querySelector('#inherit')], 500);
    },
  );

  test('author universal rule overrides UA defaults and preserves importance order', () {
    final doc = html.parse(
      '<style>* {font-weight:300} h1 {font-weight:500!important} h1 {font-weight:600!important}</style><h1 style="font-weight:100">Heading</h1><b>Thin</b>',
    );
    final values = resolveFlowCssFontWeights(doc);
    expect(values[doc.querySelector('h1')], 600);
    expect(values[doc.querySelector('b')], 300);
  });

  for (final value in [
    '0',
    '-100',
    '950',
    '450',
    '500.5',
    'NaN',
    '1000',
    'bogus',
    'url(a)',
    '400 700',
  ]) {
    test('unsupported weight preserves previous valid declaration: $value', () {
      final doc = html.parse(
        '<p style="font-weight:500;font-weight:$value">A</p>',
      );
      expect(resolveFlowCssFontWeights(doc)[doc.querySelector('p')], 500);
    });
  }

  test(
    'case, escaped keywords and exact integral decimal weights normalize',
    () {
      final doc = html.parse(
        r'<p style="font-weight:500.0"><b style="font-weight:\6e ormal">Normal</b><span style="font-weight:BOLD">Bold</span></p>',
      );
      final values = resolveFlowCssFontWeights(doc);
      expect(values[doc.querySelector('p')], 500);
      expect(values[doc.querySelector('b')], 400);
      expect(values[doc.querySelector('span')], 700);
    },
  );
}
