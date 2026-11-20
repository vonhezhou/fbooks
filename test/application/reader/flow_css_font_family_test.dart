import 'package:fbooks/application/reader/flow_css_font_family.dart';
import 'package:fbooks/application/reader/flow_css_font_family_value.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';
import 'package:html/parser.dart' as html;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('named families preserve escaped strings and distinguish generic keywords from quoted names', () {
    for (final keyword in [
      'serif',
      'sans-serif',
      'cursive',
      'fantasy',
      'monospace',
      'system-ui',
      'math',
      'ui-serif',
      'ui-sans-serif',
      'ui-monospace',
      'ui-rounded',
    ]) {
      expect(parseFlowCssNamedFontFamily(keyword.toUpperCase()), isNull);
      expect(parseFlowCssNamedFontFamily('"$keyword"'), keyword);
      expect(parseFlowCssFontFamilies('Book $keyword'), isNull);
    }
    for (final value in [
      'Book,serif',
      'inherit',
      'Book unset',
      '"Book" Face',
      'Book!garbage',
    ]) {
      expect(parseFlowCssNamedFontFamily(value), isNull, reason: value);
    }
    expect(parseFlowCssNamedFontFamily(r'"\42 ook"'), 'Book');
    expect(parseFlowCssNamedFontFamily(r'Book\ Face'), 'Book Face');
    expect(parseFlowCssNamedFontFamily('"  Spaced  "'), '  Spaced  ');
    expect(parseFlowCssNamedFontFamily('""'), '');
  });
  for (final entry in <String, List<String>>{
    '"Book, Face", serif': ['Book, Face', 'serif'],
    'Book /**/ Face, SANS-SERIF': ['Book Face', 'sans-serif'],
    r'\42 ook\ Face, serif': ['Book Face', 'serif'],
    r'"Say \"Hi\"", monospace': ['Say "Hi"', 'monospace'],
    r'"Book\2c Face",serif': ['Book,Face', 'serif'],
    '"  Spaced  ", ""': ['  Spaced  ', ''],
    '"initial", "serif"': ['initial', 'serif'],
    '"漢字", العربية': ['漢字', 'العربية'],
    '"A\\\nB", serif': ['AB', 'serif'],
  }.entries) {
    test('font family preserves complete name and list: ${entry.key}', () {
      expect(parseFlowCssFontFamilies(entry.key), entry.value);
    });
  }
  for (final value in [
    '',
    'serif,',
    ',serif',
    'Book,,serif',
    '"Book" Face',
    'Face "Book"',
    'Red/Black,serif',
    'test@foo',
    'Hawaii 5-0',
    '#POUND',
    'url(font)',
    'inherit',
    'Book unset',
    'serif Book',
    '"unterminated',
    '"raw\nnewline"',
  ]) {
    test('invalid complete family list is rejected: $value', () {
      expect(parseFlowCssFontFamilies(value), isNull);
    });
  }
  for (final tag in ['code', 'pre', 'kbd', 'samp', 'tt']) {
    test('UA $tag monospace yields to author font family', () {
      final doc = html.parse(
        '<$tag id="a">A</$tag><$tag id="b" style="font-family:Book,serif">B</$tag>',
      );
      final families = resolveFlowCssFontFamilies(doc);
      expect(families[doc.querySelector('#a')], ['monospace']);
      expect(families[doc.querySelector('#b')], ['Book', 'serif']);
    });
  }
  test('initial clears monospace and inherit or unset retains parent list', () {
    final doc = html.parse(
      '<code><span id="initial" style="font-family:initial">A</span>'
      '<span id="inherit" style="font-family:inherit">B</span>'
      '<span id="unset" style="font-family:unset">C</span></code>',
    );
    final families = resolveFlowCssFontFamilies(doc);
    expect(families[doc.querySelector('#initial')], isEmpty);
    expect(families[doc.querySelector('#inherit')], ['monospace']);
    expect(families[doc.querySelector('#unset')], ['monospace']);
  });
  test('family shorthand preserves source order and importance', () {
    final doc = html.parse(
      '<style>*{font-family:Book,serif}#a{font:italic 18px Alternate,serif!important}</style>'
      '<code id="a" style="font-family:Inline">A</code>'
      '<p style="font:18px First,serif;font-family:Last,monospace">B</p>',
    );
    final families = resolveFlowCssFontFamilies(doc);
    expect(families[doc.querySelector('#a')], ['Alternate', 'serif']);
    expect(families[doc.querySelector('p')], ['Last', 'monospace']);
  });
  test('escaped identifiers and strings retain meaning through CSS parser', () {
    final doc = html.parse(
      r'''<p style='font-family:\42 ook\ Face, "Say \"Hi\"",serif'>A</p>''',
    );
    expect(resolveFlowCssFontFamilies(doc)[doc.querySelector('p')], [
      'Book Face',
      'Say "Hi"',
      'serif',
    ]);
  });
  test('invalid later family retains complete previous list', () {
    final doc = html.parse(
      '<p style="font-family:Book,serif;font-family:Red/Black">A</p>',
    );
    expect(resolveFlowCssFontFamilies(doc)[doc.querySelector('p')], [
      'Book',
      'serif',
    ]);
  });
  test(
    'serialized family strings preserve delimiters, escapes and whitespace',
    () {
      const names = [
        'Book, Face',
        'Say "Hi"',
        r'Back\slash',
        '  Spaced  ',
        'A\nB',
        '😀',
      ];
      expect(
        parseFlowCssFontFamilies(names.map(serializeFlowCssString).join(',')),
        names,
      );
    },
  );
}
