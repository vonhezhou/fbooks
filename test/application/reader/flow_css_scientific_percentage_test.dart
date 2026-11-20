import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_margin.dart';
import 'package:fbooks/application/reader/flow_css_padding.dart';
import 'package:fbooks/application/reader/flow_css_font_family.dart';
import 'package:fbooks/application/reader/flow_css_font_weight.dart';
import 'package:fbooks/application/reader/flow_css_font_style.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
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
  test('restored percentage font sizes retain valid types and reject malformed values', () {
    for (final (value, valid) in [
      ('1e2%', true),
      ('0e2%%', false),
      ('1e999%', false),
    ]) {
      for (final source in roundTrips(
        'p{font-weight:400;font-style:italic;font:bold $value serif}',
      )) {
        final document = html.parse('<style>$source</style><p>Text</p>');
        final p = document.querySelector('p')!;
        expect(resolveFlowCssFontWeights(document)[p], valid ? 700 : 400);
        expect(
          resolveFlowCssFontStyles(document)[p],
          valid ? FlowFontStyle.normal : FlowFontStyle.italic,
        );
      }
    }
  });
  test('scientific percentages retain later declarations and rules including invalid ranges', () {
    for (final (value, expected, accepted) in [
      ('1e1%', 10.0, true),
      ('1E+2%', 100.0, true),
      ('.5e-1%', .05, true),
      ('0e-2%', 0.0, true),
      ('-1e1%', 4.0, false),
      ('1e999%', 4.0, false),
      ('0e2%%', 4.0, false),
    ]) {
      for (final source in roundTrips(
        'p{padding:4px;padding:$value;font-style:italic}p{text-decoration-line:underline}',
      )) {
        final document = html.parse('<style>$source</style><p>Text</p>');
        final p = document.querySelector('p')!;
        expect(
          resolveFlowCssPadding(document)[p]!.leftToRight.top.value,
          expected,
          reason: source,
        );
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
          '(padding:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        accepted,
        reason: value,
      );
      final document = html.parse(
        '<p style="padding:4px;padding:$value;font-style:italic">Text</p>',
      );
      expect(
        resolveFlowCssPadding(
          document,
        )[document.querySelector('p')]!.leftToRight.top.value,
        expected,
      );
    }
  });

  test('percentage restoration uses source positions and keeps ordinary zero percentages', () {
    for (final source in roundTrips(
      'p.a{padding:1e1%}p.b{padding:0%}p.c{padding:2e1%;margin:-1e1%}',
    )) {
      final document = html.parse(
        '<style>$source</style><p class="a">A</p><p class="b">B</p><p class="c">C</p>',
      );
      final padding = resolveFlowCssPadding(document);
      expect(
        document
            .querySelectorAll('p')
            .map((p) => padding[p]!.leftToRight.top.value),
        [10, 0, 20],
      );
      final margin = resolveFlowCssMargin(
        document,
      )[document.querySelector('.c')]!.leftToRight.top;
      expect(
        margin.resolve(fontSize: 20, rootFontSize: 20, containingWidth: 200),
        -20,
      );
    }
    expect(
      flowCssSupportsApplies(
        'not (padding:1e999%)',
        supportsDeclaration: flowCssDeclarationSupport,
      ),
      isTrue,
    );
    expect(
      flowCssSupportsApplies(
        'not (width:1e1%)',
        supportsDeclaration: flowCssDeclarationSupport,
      ),
      isFalse,
    );
  });

  test('percentage protection preserves strings and refuses to repair malformed number prefixes', () {
    for (final source in roundTrips(
      'p{font-family:"1e2%";padding:1e1%;background-image:url("1e2%25.png")}',
    )) {
      final document = html.parse('<style>$source</style><p>Text</p>');
      expect(
        resolveFlowCssFontFamilies(document)[document.querySelector('p')],
        ['1e2%'],
      );
      expect(source, contains('1e2%25.png'));
    }
    for (final value in ['++1e1%', '0..5e1%']) {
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
  });
}
