import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_padding.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:fbooks/application/reader/flow_css_table_dimensions.dart';
import 'package:fbooks/application/reader/flow_css_table_spacing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

Iterable<String> roundTrips(String source) sync* {
  yield source;
  final sheet = parseFlowCssStyleSheet(source);
  for (final node in [sheet, sheet.clone()]) {
    final printer = FlowCssPrinter();
    node.visit(printer);
    yield printer.toString();
  }
}

void main() {
  test('damaged simple lengths retain previous values and later rules', () {
    for (final value in ['0..5px', '1..5px', '++1px', '1.px', '1px%']) {
      for (final source in roundTrips(
        'p{padding:4px;padding:$value;font-style:italic}p{font-weight:bold}',
      )) {
        final document = html.parse('<style>$source</style><p>Text</p>');
        final p = document.querySelector('p')!;
        expect(
          resolveFlowCssPadding(document)[p]!.leftToRight.top.value,
          4,
          reason: source,
        );
        expect(
          resolveFlowCss(
            document,
            properties: {'font-style', 'font-weight'},
          )[p],
          {'font-style': 'italic', 'font-weight': 'bold'},
        );
      }
      final document = html.parse(
        '<p style="padding:4px;padding:$value;font-style:italic">Text</p>',
      );
      expect(
        resolveFlowCssPadding(
          document,
        )[document.querySelector('p')]!.leftToRight.top.value,
        4,
      );
    }
  });

  test('damaged table dimensions and spacing cannot become recovered numeric prefixes', () {
    for (final source in roundTrips(
      'table{border-spacing:6px;border-spacing:0..5px}tr{height:30px;height:0..5px}td{width:40px;width:1..5px;height:20px;height:0..5px;font-style:italic}',
    )) {
      final document = html.parse(
        '<style>$source</style><table><tr><td>Cell</td></tr></table>',
      );
      final table = document.querySelector('table')!,
          row = document.querySelector('tr')!,
          cell = document.querySelector('td')!;
      expect(resolveFlowCssTableSpacing(document)[table]!.horizontal.value, 6);
      expect(resolveFlowCssTableHeights(document)[row]!.value, 30);
      expect(resolveFlowCssTableHeights(document)[cell]!.value, 20);
      expect(resolveFlowCssTableWidths(document)[cell]!.value, 40);
      expect(resolveFlowCss(document, properties: {'font-style'})[cell], {
        'font-style': 'italic',
      });
    }
  });

  test('length query recovery preserves not semantics and valid numeric token adjacency', () {
    for (final value in ['0..5px', '++1px', '1px%']) {
      expect(
        flowCssSupportsApplies(
          '(padding:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isFalse,
      );
      expect(
        flowCssSupportsApplies(
          'not (padding:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isTrue,
      );
      expect(
        flowCssSupportsApplies(
          'not (width:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isFalse,
      );
    }
    for (final (value, top, right) in [
      ('0+.5px', 0.0, .5),
      ('1px/**/2px', 1.0, 2.0),
    ]) {
      final document = html.parse(
        '<style>p{padding:4px;padding:$value;font-style:italic}</style><p>Text</p>',
      );
      final padding = resolveFlowCssPadding(
        document,
      )[document.querySelector('p')]!.leftToRight;
      expect(padding.top.value, top, reason: value);
      expect(padding.right.value, right);
      expect(
        flowCssSupportsApplies(
          '(padding:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isTrue,
      );
    }
  });
}
