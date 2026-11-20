import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_font_weight.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_padding.dart';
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
  test('important counter descriptors are ignored before parsing without changing string symbols', () {
    for (final flag in [
      '!important',
      '!IMPORTANT',
      r'!\69 mportant',
      r'!/**/\69 mportant/**/',
    ]) {
      for (final end in ['}', '']) {
        for (final source in roundTrips(
          '@counter-style Named{system:cyclic;symbols:"good";symbols:"bad"$flag;suffix:"!important";prefix:"bad"$flag$end',
        )) {
          final registry = FlowCounterRegistry([source]);
          expect(registry.marker(1, 'Named'), 'good!important', reason: source);
        }
      }
      for (final source in roundTrips('p{padding:4px$flag')) {
        final document = html.parse(
          '<style>$source</style><p style="padding:8px">Text</p>',
        );
        expect(
          resolveFlowCssPadding(
            document,
          )[document.querySelector('p')]!.leftToRight.top.value,
          4,
        );
      }
    }
  });
  test('priority consumes complete tokens without rewriting strings URLs or escaped whitespace', () {
    for (final flag in [
      r'!\69 mportant',
      '!IMPORTANT',
      r'!/**/\69 mportant/**/',
    ]) {
      for (final value in [
        r'url(image/*variant*/.png)',
        r'url(image/*variant.png)',
        '"!important"',
        r'Named\ ',
      ]) {
        expect(splitFlowCssDeclarationPriority('$value $flag'), (
          value: value,
          important: true,
        ));
      }
    }
    expect(splitFlowCssDeclarationPriority('Named\\\t !important'), (
      value: 'Named\\\t',
      important: true,
    ));
    for (final value in [
      r'bold\!important',
      'bold!im/**/portant',
      'bold!important\u00a0',
      'bold!\u00a0important',
      'fn(!important)',
      '"!important"',
    ]) {
      expect(
        splitFlowCssDeclarationPriority(value).important,
        isFalse,
        reason: value,
      );
    }
    expect(
      splitFlowCssDeclarationPriority('bold!im/**/portant').value,
      'bold!im portant',
    );
  });

  test('escaped priority wins cascade and support agrees with ordinary and inline declarations', () {
    for (final (flag, valid) in [
      (r'!\69 mportant', true),
      ('!IMPORTANT', true),
      (r'!/**/\69 mportant/**/', true),
      (r'\!important', false),
      ('!im/**/portant', false),
      ('!important\u00a0', false),
      ('!\u00a0important', false),
    ]) {
      for (final source in roundTrips(
        'p{padding:2px;padding:4px$flag;padding:8px;font-weight:400;font-weight:bold$flag;font-weight:500;font-style:italic}',
      )) {
        final document = html.parse('<style>$source</style><p>Text</p>');
        final p = document.querySelector('p')!;
        expect(
          resolveFlowCssPadding(document)[p]!.leftToRight.top.value,
          valid ? 4 : 8,
          reason: source,
        );
        expect(
          resolveFlowCssFontWeights(document)[p],
          valid ? 700 : 500,
          reason: source,
        );
        expect(resolveFlowCss(document, properties: {'font-style'})[p], {
          'font-style': 'italic',
        });
      }
      final inline = html.parse(
        '<p style="padding:4px$flag;padding:8px;font-weight:bold$flag;font-weight:500">Text</p>',
      );
      final p = inline.querySelector('p')!;
      expect(
        resolveFlowCssPadding(inline)[p]!.leftToRight.top.value,
        valid ? 4 : 8,
      );
      expect(resolveFlowCssFontWeights(inline)[p], valid ? 700 : 500);
      for (final declaration in ['font-weight:bold$flag', 'padding:4px$flag']) {
        expect(
          flowCssSupportsApplies(
            '($declaration)',
            supportsDeclaration: flowCssDeclarationSupport,
          ),
          valid,
          reason: declaration,
        );
        expect(
          flowCssSupportsApplies(
            'not ($declaration)',
            supportsDeclaration: flowCssDeclarationSupport,
          ),
          !valid,
          reason: declaration,
        );
      }
    }
  });

  test('priority normalization preserves conditional gates and rejects malformed declaration structure', () {
    for (final source in roundTrips(
      r'@supports (padding:4px!\69 mportant){p{padding:4px!\69 mportant;padding:8px}} @supports not (font-weight:bold!\69 mportant){p{padding:16px!important}}',
    )) {
      final document = html.parse('<style>$source</style><p>Text</p>');
      expect(
        resolveFlowCssPadding(
          document,
        )[document.querySelector('p')]!.leftToRight.top.value,
        4,
      );
    }
    expect(
      flowCssSupportsApplies(
        '(font-weight:bold;)',
        supportsDeclaration: (_, _) => true,
      ),
      isFalse,
    );
    expect(
      flowCssSupportsApplies(
        'not (width:4px!IMPORTANT)',
        supportsDeclaration: flowCssDeclarationSupport,
      ),
      isFalse,
    );
  });
}
