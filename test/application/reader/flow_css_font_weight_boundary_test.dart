import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_font_family.dart';
import 'package:fbooks/application/reader/flow_css_font_style.dart';
import 'package:fbooks/application/reader/flow_css_font_weight.dart';
import 'package:fbooks/application/reader/flow_css_font_weight_value.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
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
  test('weight numeric syntax and CSS whitespace agree across source and queries', () {
    for (final value in [
      '100.',
      '100\u00a0',
      '\u00a0100',
      'bold\u00a0',
      'bold\u2009',
      r'b\6f ld'
          '\u00a0',
    ]) {
      expect(parseFlowCssFontWeight(value), isNull, reason: value);
      for (final source in roundTrips(
        'p{font-weight:400;font-weight:$value;font-style:italic}p{text-decoration-line:underline}',
      )) {
        final document = html.parse('<style>$source</style><p>Text</p>');
        final p = document.querySelector('p')!;
        expect(resolveFlowCssFontWeights(document)[p], 400, reason: source);
        expect(
          resolveFlowCss(
            document,
            properties: {'font-style', 'text-decoration-line'},
          )[p],
          {'font-style': 'italic', 'text-decoration-line': 'underline'},
        );
      }
      expect(
        flowCssSupportsApplies(
          '(font-weight:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isFalse,
      );
      expect(
        flowCssSupportsApplies(
          'not (font-weight:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isTrue,
      );
    }
  });

  test('valid CSS whitespace priority relative weights and escaped keywords retain semantics', () {
    expect(
      flowCssSupportsApplies(
        '(font-weight:700)',
        supportsDeclaration: (property, value) =>
            property == 'font-weight' && value == '700',
      ),
      isTrue,
    );
    for (final (value, weight) in [
      ('\t5e2\r\n!important', 500),
      (r'\62 old !important', 700),
      ('bolder', 700),
      ('lighter', 100),
      ('100.0', 100),
    ]) {
      for (final source in roundTrips(
        'p{font-weight:400;font-weight:$value}',
      )) {
        final document = html.parse('<style>$source</style><p>Text</p>');
        expect(
          resolveFlowCssFontWeights(document)[document.querySelector('p')],
          weight,
          reason: source,
        );
      }
      expect(
        flowCssSupportsApplies(
          '(font-weight:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isTrue,
      );
    }
    for (final value in ['bold!important\u00a0', 'bold!\u00a0important']) {
      final document = html.parse(
        '<p style="font-weight:400;font-weight:$value;font-style:italic">Text</p>',
      );
      expect(
        resolveFlowCssFontWeights(document)[document.querySelector('p')],
        400,
      );
      expect(
        flowCssSupportsApplies(
          '(font-weight:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isFalse,
      );
    }
  });

  test('unknown weight keywords with non CSS whitespace cannot reset font shorthand', () {
    for (final value in [
      'bold\u00a0',
      'bold\u2009',
      r'b\6f ld'
          '\u00a0',
    ]) {
      for (final source in roundTrips(
        'p{font-weight:400;font-style:italic;font-family:Old;font:$value 18px serif}',
      )) {
        final document = html.parse('<style>$source</style><p>Text</p>');
        final p = document.querySelector('p')!;
        expect(resolveFlowCssFontWeights(document)[p], 400, reason: source);
        expect(resolveFlowCssFontStyles(document)[p], FlowFontStyle.italic);
        expect(resolveFlowCssFontFamilies(document)[p], ['Old']);
      }
    }
  });
}
