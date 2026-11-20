import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_margin.dart';
import 'package:fbooks/application/reader/flow_css_padding.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:fbooks/application/reader/flow_css_table_dimensions.dart';
import 'package:fbooks/application/reader/flow_css_table_spacing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test(
    'scientific lengths preserve units, signs and finite conversion guards',
    () {
      for (final (source, expected) in [
        ('1e2px', 100.0),
        ('1E+2pt', 400 / 3),
        ('.5e-1em', 1.0),
        ('2e-1rem', 4.0),
        ('1e1%', 30.0),
        ('0e2', 0.0),
      ]) {
        expect(
          parseFlowCssLength(source)!
              .resolve(fontSize: 20, rootFontSize: 20, containingWidth: 300),
          closeTo(expected, .0001),
          reason: source,
        );
      }
      expect(parseFlowCssLength('-1e2px'), isNull);
      expect(parseFlowCssLength('-1e2px', allowNegative: true)!.value, -100);
      expect(parseFlowCssLength('1e308in'), isNull);
      expect(parseFlowCssLength('1e308em', scale: 2), isNull);
      for (final value in [
        '1e309px',
        '1e+px',
        '1e--2px',
        '1e 2px',
        '1e2 px',
        '1e2',
        'NaNpx',
        'Infinitypx',
      ]) {
        expect(parseFlowCssLength(value), isNull, reason: value);
      }
    },
  );

  test('cascade, cloned printing and table projection share scientific lengths', () {
    const source =
        'p{padding:1e2px 1e1%;margin-inline:-1e1px 1E+2pt}table{border-spacing:1e-1em 2e1px}td{width:1e2px;height:4e1px}';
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
          table = document.querySelector('table')!,
          cell = document.querySelector('td')!;
      final padding = resolveFlowCssPadding(document)[p]!.leftToRight;
      expect(padding.top.value, 100, reason: css);
      expect(
        padding.right.resolve(
          fontSize: 20,
          rootFontSize: 20,
          containingWidth: 300,
        ),
        30,
      );
      final margin = resolveFlowCssMargin(document)[p]!.leftToRight;
      expect(margin.left!.value, -10);
      expect(margin.right!.value, closeTo(400 / 3, .0001));
      expect(resolveFlowCssTableSpacing(document)[table]!.horizontal.value, .1);
      expect(resolveFlowCssTableSpacing(document)[table]!.vertical.value, 20);
      expect(resolveFlowCssTableWidths(document)[cell]!.value, 100);
      expect(resolveFlowCssTableHeights(document)[cell]!.value, 40);
    }
  });

  test('scientific length queries agree with actual cascade and negative restrictions', () {
    for (final (property, value, accepted) in [
      ('padding', '1e2px', true),
      ('padding', '1e-1em', true),
      ('margin', '-1e2px', true),
      ('padding', '-1e2px', false),
      ('padding', '1e309px', false),
      ('padding', '1e+px', false),
      ('padding', '1e1%', true),
    ]) {
      expect(flowCssDeclarationSupport(property, value), accepted);
      expect(
        flowCssSupportsApplies(
          '($property:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        accepted,
        reason: '$property:$value',
      );
      final document = html.parse(
        '<style>p{padding:4px;margin:4px;$property:$value}</style><p>Text</p>',
      );
      final p = document.querySelector('p')!;
      final actual = property == 'padding'
          ? resolveFlowCssPadding(document)[p]!.leftToRight.top.value
          : resolveFlowCssMargin(document)[p]!.leftToRight.top.value;
      expect(
        actual,
        accepted
            ? (property == 'margin'
                  ? -100
                  : value == '1e-1em'
                  ? 0.1
                  : value == '1e1%'
                  ? 10
                  : 100)
            : 4,
      );
    }
    expect(flowCssDeclarationSupport('width', '1e2px'), isNull);
  });

  test('scientific reconstruction never joins whitespace comments or quoted identities', () {
    for (final value in ['1 e2px', '1/**/e2px', '1e +2px', '1e/**/+2px']) {
      final document = html.parse(
        '<style>p{padding:4px;padding:$value;font-style:italic}</style><p>Text</p>',
      );
      final p = document.querySelector('p')!;
      expect(
        resolveFlowCssPadding(document)[p]!.leftToRight.top.value,
        4,
        reason: value,
      );
      expect(resolveFlowCss(document, properties: {'font-style'})[p], {
        'font-style': 'italic',
      });
    }
    final sheet = parseFlowCssStyleSheet(
      'p{font-family:"1e2px";background-image:url("1e2px.png")}',
    );
    final printer = FlowCssPrinter();
    sheet.visit(printer);
    expect(printer.toString(), contains('"1e2px"'));
    expect(printer.toString(), contains('"1e2px.png"'));
    for (final value in ['1e2px%', '0e2%%']) {
      final document = html.parse(
        '<style>p{padding:4px;padding:$value}</style><p>Text</p>',
      );
      expect(
        resolveFlowCssPadding(
          document,
        )[document.querySelector('p')]!.leftToRight.top.value,
        4,
      );
    }
  });
}
