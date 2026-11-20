import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_attribute_value.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (attribute, value) in <(String, String)>[
    (r'[data-x="\57 ord"]', 'Word'),
    (r'[data-x~="\77 ord"]', 'yes word'),
    (r'[data-x|="\75 rn:part"]', 'urn:part-more'),
    (r'[data-x^="\77 ord"]', 'wordpart'),
    (r'[data-x$="\77 ord"]', 'yesword'),
    (r'[data-x*="\6f r"]', 'Word'),
    (r'[data-x="\000057ord"]', 'Word'),
    (r'[data-x="\41 BC" i]', 'abc'),
    (r'[data-x="say \"Hi\""]', 'say "Hi"'),
    (r'[data-x="say \22 Hi\22 "]', 'say "Hi"'),
    (r'[data-x="path\\tail"]', r'path\tail'),
    (r'[data-x="\5c 20"]', r'\20'),
    (r'[data-x="\0 "]', '\uFFFD'),
    (r'[data-x="\d800 "]', '\uFFFD'),
    (r'[data-x="\110000 "]', '\uFFFD'),
    (r'[data-x="\1F600 "]', '😀'),
    (r'[data-x="\41\42\43"]', 'ABC'),
    (r'[data-x="\5d #fake.fake"]', ']#fake.fake'),
    ('[data-x="a/*b"]', 'a/*b'),
    (r'[data-x="\2f *"]', '/*'),
    (
      '[data-x="${String.fromCharCode(92)}61${String.fromCharCode(13)}${String.fromCharCode(10)}URL(probe.png)"]',
      'aURL(probe.png)',
    ),
    (
      '[data-x="line${String.fromCharCode(92)}${String.fromCharCode(10)}next"]',
      'linenext',
    ),
    (
      '[data-x="line${String.fromCharCode(92)}${String.fromCharCode(13)}${String.fromCharCode(10)}next"]',
      'linenext',
    ),
    (
      '[data-x="${String.fromCharCode(92)}61${String.fromCharCode(13)}${String.fromCharCode(10)}b"]',
      'ab',
    ),
  ]) {
    for (final negated in [false, true]) {
      test(
        'quoted attribute value preserves one CSS decode, negated=$negated: $attribute',
        () {
          final selector = negated ? 'p:not($attribute)' : 'p$attribute';
          expect(flowCssSupportsSelector(selector), isTrue, reason: selector);
          final source =
              '@supports selector($selector) {$selector{font-weight:bold}}';
          final sheet = parseFlowCssStyleSheet(source);
          final printer = FlowCssPrinter();
          sheet.visit(printer);
          final clone = FlowCssPrinter();
          sheet.clone().visit(clone);
          for (final css in [source, printer.toString(), clone.toString()]) {
            final document = html.parse(
              '<style>$css</style><p id="a">Alpha</p><p id="b">Beta</p>',
            );
            document.getElementById('a')!.attributes['data-x'] = value;
            document.getElementById('b')!.attributes['data-x'] = 'other';
            final styles = resolveFlowCss(
              document,
              properties: {'font-weight'},
            );
            expect(
              styles[document.getElementById('a')]?['font-weight'],
              negated ? null : 'bold',
              reason: css,
            );
            expect(
              styles[document.getElementById('b')]?['font-weight'],
              negated ? 'bold' : null,
              reason: css,
            );
          }
        },
      );
    }
  }

  test(
    'literal NUL and unpaired surrogates normalize before string decoding',
    () {
      for (final code in [0, 0xd800, 0xdfff]) {
        final source = '[x="${String.fromCharCode(code)}"]';
        final token = parseFlowCssAttributeValue(source, 0)!;
        expect(token.value, '\uFFFD');
        expect(token.requiresProtection, isTrue);
      }
    },
  );

  test('actual field comments and identifier escapes remain unsupported', () {
    for (final selector in [
      r'p[data-x=\57 ord]',
      r'p[data-\78="word"]',
      r'p[data-x="word" \69]',
      'p[data-x/**/="word"]',
      'p[data-x="raw\nnewline"]',
      'p[data-x="raw\r\nnewline"]',
      'p[data-x="unterminated]',
      r'p[data-x="unfinished\',
    ]) {
      expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
    }
  });
}
