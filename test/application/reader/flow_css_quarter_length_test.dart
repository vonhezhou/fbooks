import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_decoration.dart';
import 'package:fbooks/application/reader/flow_css_font_weight.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_margin.dart';
import 'package:fbooks/application/reader/flow_css_padding.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:fbooks/application/reader/flow_css_table_dimensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('quarter millimeters retain absolute conversion and finite guards', () {
    for (final source in ['4Q', '4q', '4e0Q']) {
      expect(
        parseFlowCssLength(source)!.value,
        closeTo(parseFlowCssLength('1mm')!.value, 1e-10),
      );
    }
    expect(parseFlowCssLength('1e308Q')!.value.isFinite, isTrue);
    expect(parseFlowCssLength('1e309Q'), isNull);
    expect(parseFlowCssLength('-4Q'), isNull);
    expect(
      parseFlowCssLength('-4Q', allowNegative: true)!.value,
      closeTo(-96 / 25.4, 1e-10),
    );
  });

  test('quarter lengths agree across cascade queries table font and cloned printing', () {
    const source =
        'p{padding:4Q;margin:-4q;border:4Q solid red;font:bold 4Q serif}td{width:4e1Q;height:4Q}';
    final sheet = parseFlowCssStyleSheet(source);
    final styles = [source];
    for (final node in [sheet, sheet.clone()]) {
      final printer = FlowCssPrinter();
      node.visit(printer);
      styles.add(printer.toString());
    }
    for (final css in styles) {
      final document = html.parse(
        '<style>$css</style><p>Text</p><table><tr><td>Cell</td></tr></table>',
      );
      final p = document.querySelector('p')!,
          cell = document.querySelector('td')!;
      expect(
        resolveFlowCssPadding(document)[p]!.leftToRight.top.value,
        closeTo(96 / 25.4, 1e-10),
      );
      expect(
        resolveFlowCssMargin(document)[p]!.leftToRight.top.value,
        closeTo(-96 / 25.4, 1e-10),
      );
      expect(
        resolveFlowCssTableWidths(document)[cell]!.value,
        closeTo(960 / 25.4, 1e-10),
      );
      expect(
        resolveFlowCssTableHeights(document)[cell]!.value,
        closeTo(96 / 25.4, 1e-10),
      );
      expect(resolveFlowCssFontWeights(document)[p], 700);
      expect(
        resolveFlowCssDecoration(document)[p]!.leftToRight.top.width.value,
        closeTo(96 / 25.4, 1e-10),
      );
    }
    for (final (property, value, expected) in [
      ('padding', '4Q', true),
      ('margin', '-4q', true),
      ('padding', '-4Q', false),
      ('padding', '1e309Q', false),
    ]) {
      expect(
        flowCssSupportsApplies(
          '($property:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        expected,
      );
    }
    expect(flowCssDeclarationSupport('width', '4Q'), isNull);
  });

  test('quarter unit repair preserves token boundaries and quoted resource identity', () {
    for (final value in ['4 Q', '4/**/Q', '4Q%', '4QQ']) {
      final document = html.parse(
        '<style>p{padding:4px;padding:$value}</style><p>Text</p>',
      );
      expect(
        resolveFlowCssPadding(
          document,
        )[document.querySelector('p')]!.leftToRight.top.value,
        4,
        reason: value,
      );
    }
    final sheet = parseFlowCssStyleSheet(
      'p{font-family:"4Q";background-image:url("4Q.png")}',
    );
    final printer = FlowCssPrinter();
    sheet.visit(printer);
    expect(printer.toString(), contains('"4Q"'));
    expect(printer.toString(), contains('"4Q.png"'));
  });
}
