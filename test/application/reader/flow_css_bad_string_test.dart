import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_font_family.dart';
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

void expectStyles(String source, Map<String, String> expected) {
  for (final css in roundTrips(source)) {
    final document = html.parse('<style>$css</style><p>Text</p>');
    expect(
      resolveFlowCss(document, properties: expected.keys.toSet())[document
          .querySelector('p')],
      expected,
      reason: css,
    );
    expect(document.body!.text, 'Text');
  }
}

void main() {
  test('bad string declarations stop at raw LF CR CRLF and FF and preserve later styles', () {
    for (final newline in ['\n', '\r', '\r\n', '\f']) {
      expectStyles(
        'p{font-weight:400;font-family:"bad$newline;font-style:italic}p{text-decoration-line:underline}',
        {
          'font-weight': '400',
          'font-style': 'italic',
          'text-decoration-line': 'underline',
        },
      );
      final document = html.parse(
        '<p style="font-weight:400;font-family:\'bad$newline;font-style:italic">Text</p>',
      );
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.querySelector('p')],
        {'font-weight': '400', 'font-style': 'italic'},
      );
    }
  });

  test('bad strings in nested functions and before closing brace do not consume later rules', () {
    for (final declaration in [
      'font-family:future("bad\n);',
      "font-family:'bad\n",
    ]) {
      expectStyles('p{font-weight:400;$declaration}p{font-style:italic}', {
        'font-weight': '400',
        'font-style': 'italic',
      });
    }
    expectStyles('p{font-weight:400;font-family:"bad\n', {
      'font-weight': '400',
    });
  });

  test('bad strings invalidate complete qualified and at rule heads without leaking their bodies', () {
    for (final rule in [
      'p[data-x="bad\n]{font-weight:bold}',
      'p,"bad\n;p{font-weight:bold}',
      '@media "bad\n{p{font-weight:bold}}',
      '@supports (future:"bad\n){p{font-weight:bold}}',
      '@font-face "bad\n{font-family:Bad;src:url(bad.ttf)}',
      '@counter-style "bad\n{system:cyclic;symbols:"bad"}',
      '@import "bad\n;',
    ]) {
      expectStyles(
        '@media screen{p{font-weight:400}$rule p{font-style:italic}}p{text-decoration-line:underline}',
        {
          'font-weight': '400',
          'font-style': 'italic',
          'text-decoration-line': 'underline',
        },
      );
    }
  });

  test('escaped line continuations and comment newlines remain valid strings', () {
    for (final newline in ['\n', '\r', '\r\n', '\f']) {
      for (final css in roundTrips(
        'p{font-family:"Good\\${newline}Name";/* "bad$newline */font-style:italic}',
      )) {
        final document = html.parse('<style>$css</style><p>Text</p>');
        expect(
          resolveFlowCssFontFamilies(document)[document.querySelector('p')],
          ['GoodName'],
        );
        expect(
          resolveFlowCss(document, properties: {'font-style'})[document
              .querySelector('p')],
          {'font-style': 'italic'},
        );
      }
    }
  });
}
