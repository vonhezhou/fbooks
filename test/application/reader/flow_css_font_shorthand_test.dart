import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_font_shorthand.dart';
import 'package:fbooks/application/reader/flow_css_font_style.dart';
import 'package:fbooks/application/reader/flow_css_font_weight.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:html/parser.dart' as html;
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final size in ['18px', '120%', '1.2em', 'large', '0']) {
    test('required font components reset omitted slant and weight: $size', () {
      expect(expandFlowCssFontShorthand('$size serif'), {
        'font-weight': 'normal',
        'font-style': 'normal',
        'font-family': 'serif',
      });
    });
  }
  for (final prefix in [
    'italic bold',
    'bold italic',
    'normal bold italic',
    'normal normal bold italic',
    'italic small-caps bold condensed',
  ]) {
    test('unordered optional components preserve supported faces: $prefix', () {
      expect(
        expandFlowCssFontShorthand('$prefix 18px/1.2em "Book, Face", serif'),
        {
          'font-weight': 'bold',
          'font-style': 'italic',
          'font-family': '"Book, Face" , serif',
        },
      );
    });
  }
  for (final value in [
    'italic',
    'bold serif',
    'bold 18px',
    '18px/',
    '18px/serif',
    '18px/-1 serif',
    '-18px serif',
    'italic italic 18px serif',
    'bold 500 18px serif',
    'normal normal normal normal normal 18px serif',
    '18px serif,',
    '18px ,serif',
    '18px "Book" Face',
    '18px serif/other',
    '18px inherit',
    'inherit 18px serif',
    'caption',
    'menu',
    '500.5 18px serif',
    'calc(10px + 1em) serif',
  ]) {
    test('unsupported or incomplete font cannot reset valid longhands: $value', () {
      final doc = html.parse(
        '<p style="font-weight:700;font-style:italic;font:${value.replaceAll('"', '&quot;')}">A</p>',
      );
      expect(resolveFlowCssFontWeights(doc)[doc.querySelector('p')], 700);
      expect(
        resolveFlowCssFontStyles(doc)[doc.querySelector('p')],
        FlowFontStyle.italic,
      );
    });
  }
  test('source order and importance apply across shorthand and longhands', () {
    final doc = html.parse(
      '<style>p{font:italic 700 18px serif!important}#a{font:20px sans-serif}#b{font-style:normal!important}</style>'
      '<p id="a" style="font-weight:100">A</p><p id="b">B</p>'
      '<div style="font-weight:900;font-style:italic"><span style="font:18px serif;font-weight:500">C</span></div>',
    );
    final weights = resolveFlowCssFontWeights(doc);
    final styles = resolveFlowCssFontStyles(doc);
    expect(weights[doc.querySelector('#a')], 700);
    expect(styles[doc.querySelector('#a')], FlowFontStyle.italic);
    expect(styles[doc.querySelector('#b')], FlowFontStyle.normal);
    expect(weights[doc.querySelector('span')], 500);
    expect(styles[doc.querySelector('span')], FlowFontStyle.normal);
  });
  for (final keyword in ['inherit', 'unset', 'initial']) {
    test('global font keyword $keyword resolves every supported face property', () {
      final doc = html.parse(
        '<p style="font-style:italic;font-weight:700"><span style="font:$keyword">A</span></p>',
      );
      expect(
        resolveFlowCssFontWeights(doc)[doc.querySelector('span')],
        keyword == 'initial' ? 400 : 700,
      );
      expect(
        resolveFlowCssFontStyles(doc)[doc.querySelector('span')],
        keyword == 'initial' ? FlowFontStyle.normal : FlowFontStyle.italic,
      );
    });
  }
  test(
    'relative weight, decimals and escaped keywords survive shared cleanup',
    () {
      final doc = html.parse(
        r'<p style="font-weight:500"><span style="font:\69 talic bolder 1em/120% Book Face,serif">A</span><b style="font:500.0 18px serif">B</b></p>',
      );
      expect(resolveFlowCssFontWeights(doc)[doc.querySelector('span')], 700);
      expect(
        resolveFlowCssFontStyles(doc)[doc.querySelector('span')],
        FlowFontStyle.italic,
      );
      expect(resolveFlowCssFontWeights(doc)[doc.querySelector('b')], 500);
    },
  );
  test('non-pixel line heights preserve all surrounding rules and original property identity', () {
    final printer = FlowCssPrinter();
    parseFlowCssStyleSheet(
      'font:hover{font:18px/1.2em serif;font:18px/12pt serif;color:#1234;fbooks-font:keep}'
      '@media screen{p{font:italic 18px/120% serif;padding:3px}}',
    ).visit(printer);
    final printed = printer.toString();
    expect(printed, contains('font:hover'));
    expect(printed, contains('font: 18px/ 1.2em serif'));
    expect(printed, contains('font: 18px/ 12pt serif'));
    expect(printed, contains('font: italic 18px/ 120% serif'));
    expect(printed, contains('#1234'));
    expect(printed, contains('fbooks-font: keep'));
    expect(printed, contains('padding: 3px'));
  });
}
