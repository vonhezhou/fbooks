import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_margin.dart';
import 'package:fbooks/application/reader/flow_css_font_family.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test(
    'raw non printable property names do not truncate a rule or later rules',
    () {
      const source =
          'p{font-weight:400;font-weight\u000b:700;font-style:italic}'
          'section p{text-decoration-line:underline}';
      final sheet = parseFlowCssStyleSheet(source);
      final printed = FlowCssPrinter();
      sheet.visit(printed);
      final cloned = FlowCssPrinter();
      sheet.clone().visit(cloned);
      for (final css in [source, printed.toString(), cloned.toString()]) {
        final document = html.parse(
          '<style>$css</style><section><p>Text</p></section>',
        );
        expect(
          resolveFlowCss(
            document,
            properties: {'font-weight', 'font-style', 'text-decoration-line'},
          )[document.querySelector('p')],
          {
            'font-weight': '400',
            'font-style': 'italic',
            'text-decoration-line': 'underline',
          },
        );
      }
    },
  );
  test('inline property names reject raw controls while leading comments retain identity', () {
    final document = html.parse(
      '<p style="font-weight:400;font-\u000bweight:700;/* comment\u000b */font-style:italic">Text</p>',
    );
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      )[document.querySelector('p')],
      {'font-weight': '400', 'font-style': 'italic'},
    );
  });
  for (final (value, expected) in [
    ('"Family\u000bName"', 'Family\u000bName'),
    ('Family\\\u000bName', 'Family\u000bName'),
    ('/* comment\u000b */ Family', 'Family'),
  ]) {
    test(
      'non printable characters retain string, escape and comment identity: $expected',
      () {
        final document = html.parse(
          '<style>p{font-family:$value;font-style:italic}section p{font-weight:bold}</style><section><p>Text</p></section>',
        );
        final p = document.querySelector('p')!;
        expect(resolveFlowCssFontFamilies(document)[p], [expected]);
        expect(
          resolveFlowCss(
            document,
            properties: {'font-style', 'font-weight'},
          )[p],
          {'font-style': 'italic', 'font-weight': 'bold'},
        );
      },
    );
  }
  for (final code in [1, 7, 11, 14, 31, 127]) {
    test(
      'raw non printable U+${code.toRadixString(16)} discards only its declaration',
      () {
        final control = String.fromCharCode(code);
        final source =
            '''
        p{margin:4px;margin:1px${control}2px;font-style:italic}
        section p{font-weight:bold}
      ''';
        final sheet = parseFlowCssStyleSheet(source);
        final printed = FlowCssPrinter();
        sheet.visit(printed);
        final cloned = FlowCssPrinter();
        sheet.clone().visit(cloned);
        for (final css in [source, printed.toString(), cloned.toString()]) {
          final document = html.parse(
            '<style>$css</style><section><p>Text</p></section>',
          );
          final p = document.querySelector('p')!;
          expect(
            resolveFlowCssMargin(document)[p]!.leftToRight.top.value,
            4,
            reason: css,
          );
          expect(
            resolveFlowCss(
              document,
              properties: {'font-style', 'font-weight'},
            )[p],
            {'font-style': 'italic', 'font-weight': 'bold'},
          );
          expect(document.body!.text, 'Text');
        }
      },
    );
  }
}
