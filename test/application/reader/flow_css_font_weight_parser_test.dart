import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_font_weight.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:html/parser.dart' as html;
import 'package:flutter_test/flutter_test.dart';

String clean(String css) {
  final printer = FlowCssPrinter();
  parseFlowCssStyleSheet(css).visit(printer);
  return printer.toString();
}

void main() {
  test(
    'decimal weights normalize without discarding adjacent valid declarations',
    () {
      final printed = clean(
        'p{font-weight:500.0!important;font-weight:500.5;padding:4px;color:#1234}',
      );
      expect(printed, contains('font-weight: 500 !important'));
      expect(printed, isNot(contains('500.5')));
      expect(printed, contains('padding: 4px'));
      expect(printed, contains('#1234'));
      final doc = html.parse('<style>$printed</style><p>A</p>');
      expect(resolveFlowCssFontWeights(doc)[doc.querySelector('p')], 500);
    },
  );

  test('nested rule declarations normalize while pseudo selectors retain their name', () {
    final printed = clean(
      '@media screen{font-weight:hover{font-weight:600.0;color:#1234}p{font-weight:500.5;font-style:italic}}',
    );
    expect(printed, contains('font-weight:hover'));
    expect(printed, contains('font-weight: 600'));
    expect(printed, contains('#1234'));
    expect(printed, contains('font-style: italic'));
    expect(printed, isNot(contains('500.5')));
  });

  test('strings, URLs, custom properties and rule names are not weight declarations', () {
    const source =
        'font-weight{--font-weight:500.5;font-family:"font-weight:500.5;{}";background-image:url("font-weight:500.5;{}")}';
    final printed = clean(source);
    expect(printed, contains('--font-weight: 500.5'));
    expect(printed, contains('font-weight:500.5;{}'));
    expect(printed, contains('background-image: url('));
  });

  test(
    'escaped property names and comment-separated importance normalize safely',
    () {
      final printed = clean(
        r'p{ font-\77 eight : 500.0 /**/ ! /*keep*/ important; font-style:italic}',
      );
      expect(printed, contains('font-weight: 500 !important'));
      expect(printed, contains('font-style: italic'));
    },
  );

  test('normalization preserves counter rule identities and escaped references after shifted offsets', () {
    const source =
        r'p{font-weight:500.0} @counter-style \45 scaped {system:cyclic;symbols:"font-weight:500.5;{}";suffix:""} ol{font-weight:600.0;list-style-type:\45 scaped}';
    final printed = clean(source);
    expect(printed, contains('@counter-style Escaped'));
    expect(printed, isNot(contains('fbooks-counter-style')));
    final result = parseFlowHtml(
      '<style>$printed</style><ol><li>A</li></ol>',
      listMarkerMode: FlowListMarkerMode.decoration,
      preserveBlockStyles: true,
    );
    expect(result.blocks.single.children.single.marker, 'font-weight:500.5;{}');
    expect(result.blocks.single.children.single.fontWeight, 600);
  });
}
