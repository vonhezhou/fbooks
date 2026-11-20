import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_decoration.dart';
import 'package:fbooks/application/reader/flow_css_font_family.dart';
import 'package:fbooks/application/reader/flow_css_font_style.dart';
import 'package:fbooks/application/reader/flow_css_font_weight.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_margin.dart';
import 'package:fbooks/application/reader/flow_css_padding.dart';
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
  test('escaped units decode once after the complete numeric token', () {
    for (final (source, expected) in [
      (r'4\Q', 96 / 25.4),
      (r'1\70 x', 1.0),
      (r'1e2\70 x', 100.0),
      (r'1\72 em', 24.0),
      ('1\\70\r\nx', 1.0),
    ]) {
      expect(
        parseFlowCssLength(source)!
            .resolve(fontSize: 18, rootFontSize: 24, containingWidth: 200),
        closeTo(expected, 1e-10),
        reason: source,
      );
    }
    for (final value in [
      r'4\65 2px',
      r'4\25',
      r'4\31 e2',
      r'1e\32 px',
      '1.px',
      '4Q\u00a0',
      '1e2\u00a0',
    ]) {
      expect(parseFlowCssLength(value), isNull, reason: value);
    }
    expect(parseFlowCssNumber('1e2\u00a0'), isNull);
  });

  test(
    'escaped units share cascade queries typography and cloned printing',
    () {
      for (final source in roundTrips(
        r'p{padding:1\70 x;margin:-1\72 em;border:4\Q solid red;font:bold 4\Q serif}',
      )) {
        final document = html.parse('<style>$source</style><p>Text</p>');
        final p = document.querySelector('p')!;
        expect(resolveFlowCssPadding(document)[p]!.leftToRight.top.value, 1);
        expect(
          resolveFlowCssMargin(document)[p]!.leftToRight.top.resolve(
            fontSize: 18,
            rootFontSize: 24,
            containingWidth: 200,
          ),
          -24,
        );
        expect(
          resolveFlowCssDecoration(document)[p]!.leftToRight.top.width.value,
          closeTo(96 / 25.4, 1e-10),
        );
        expect(resolveFlowCssFontWeights(document)[p], 700);
      }
      for (final condition in [
        r'(padding:1\70 x)',
        r'(border:4\Q solid red)',
        r'(border:4\51  solid red)',
        r'(margin:-1\72 em)',
        '(padding:1\\70\r\nx)',
      ]) {
        expect(
          flowCssSupportsApplies(
            condition,
            supportsDeclaration: flowCssDeclarationSupport,
          ),
          isTrue,
          reason: condition,
        );
      }
    },
  );

  test('escaped e percent digit units and non CSS whitespace cannot activate numeric values', () {
    for (final value in [
      r'4\65 2px',
      r'4\25',
      r'4\25 ',
      r'4\31 e2',
      r'1e\32 px',
      '4Q\u00a0',
      '1e2\u00a0',
      '0%%',
    ]) {
      for (final source in roundTrips(
        'p{padding:8px;padding:$value;font-weight:400;font-style:italic;font-family:Old;font:bold $value serif}',
      )) {
        final document = html.parse('<style>$source</style><p>Text</p>');
        final p = document.querySelector('p')!;
        expect(
          resolveFlowCssPadding(document)[p]!.leftToRight.top.value,
          8,
          reason: source,
        );
        expect(resolveFlowCssFontWeights(document)[p], 400);
        expect(resolveFlowCssFontStyles(document)[p], FlowFontStyle.italic);
        expect(resolveFlowCssFontFamilies(document)[p], ['Old']);
      }
      expect(
        flowCssSupportsApplies(
          '(padding:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isFalse,
        reason: value,
      );
    }
    expect(
      flowCssSupportsApplies(
        r'not (width:4\25)',
        supportsDeclaration: flowCssDeclarationSupport,
      ),
      isFalse,
    );
  });

  test('unit whitespace remains a boundary and finite absolute conversions avoid intermediate overflow', () {
    final font = html.parse(r'<p style="font:1e2+1\70 x serif">Text</p>');
    expect(resolveFlowCssFontWeights(font)[font.querySelector('p')], 100);
    expect(resolveFlowCssFontFamilies(font)[font.querySelector('p')], [
      'serif',
    ]);
    for (final value in [r'0+1\70 x', r'0.0.5\70 x']) {
      final document = html.parse(
        '<style>p{padding:8px;padding:$value}</style><p>Text</p>',
      );
      final padding = resolveFlowCssPadding(
        document,
      )[document.querySelector('p')]!.leftToRight;
      expect(padding.top.value, 0);
      expect(padding.right.value, value.startsWith('0+') ? 1 : .5);
      expect(
        flowCssSupportsApplies(
          '(padding:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isTrue,
      );
    }
    for (final value in [r'1 \70 x', r'1/**/\70 x']) {
      final document = html.parse(
        '<style>p{padding:8px;padding:$value;font-style:italic}</style><p>Text</p>',
      );
      final p = document.querySelector('p')!;
      expect(
        resolveFlowCssPadding(document)[p]!.leftToRight.top.value,
        8,
        reason: value,
      );
      expect(resolveFlowCss(document, properties: {'font-style'})[p], {
        'font-style': 'italic',
      });
    }
    expect(parseFlowCssLength(r'1e308\70 t')!.value.isFinite, isTrue);
    expect(parseFlowCssLength(r'1e308\69 n'), isNull);
  });
}
