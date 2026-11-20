import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (attribute, name, value) in <(String, String, String)>[
    (r'[data-\78=word]', 'data-x', 'word'),
    (r'[\c4=word]', 'Ä', 'word'),
    (r'[\212A=word]', 'K', 'word'),
    ('[Ä=word i]', 'Ä', 'word'),
    (r'[\64 ata-x=\77 ord]', 'data-x', 'word'),
    (r'[DATA-\58=Word \69]', 'data-x', 'word'),
    (r'[data-x=\57 ord \73]', 'data-x', 'Word'),
    (r'[data-x=\77 ord\69]', 'data-x', 'wordi'),
    (r'[data-x=\31 23]', 'data-x', '123'),
    (r'[data-x=two\ words]', 'data-x', 'two words'),
    (r'[data-x=\5c 20]', 'data-x', r'\20'),
    (r'[data-x=\0]', 'data-x', '\uFFFD'),
    (r'[\30 data=word]', '0data', 'word'),
    (r'[data\-x]', 'data-x', 'present'),
    (r'[data\|x=\|]', 'data|x', '|'),
    (r'[data\:x=\3b ]', 'data:x', ';'),
    (r'[data-x=\1f600]', 'data-x', '😀'),
    (r'[data-x~=w\6f rd]', 'data-x', 'yes word'),
    (r'[data-x^=\77 ord]', 'data-x', 'wordpart'),
    (r'[data-x$=\77 ord]', 'data-x', 'yesword'),
    (r'[data-x*=\6f r]', 'data-x', 'Word'),
    (r'[data-x|=\75 rn\:x]', 'data-x', 'urn:x-more'),
    (r'[data-x="WORD"\69]', 'data-x', 'word'),
    (r'[data-x=word \000049]', 'data-x', 'WORD'),
    (r'[data-\000078="word" s]', 'data-x', 'word'),
    (r'[\7c =pipe]', '|', 'pipe'),
    ('[data-${String.fromCharCode(92)}78\r\n=word]', 'data-x', 'word'),
  ]) {
    for (final negated in [false, true]) {
      test('attribute identifier identity, negated=$negated: $attribute', () {
        final selector = negated ? 'p/**/:not($attribute)' : 'p/**/$attribute';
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
          document.getElementById('a')!.attributes[name] = value;
          final styles = resolveFlowCss(document, properties: {'font-weight'});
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
      });
    }
  }

  test(
    'malformed identifier escapes and unknown flags cannot become valid fields',
    () {
      for (final attribute in [
        r'[data-x=word\]',
        r'[data-x=word \7a]',
        r'[data-x=word \130]',
        '[data-x=word İ]',
        r'[data-x=word \69s]',
        '[data-x=word${String.fromCharCode(92)}\n]',
        '[data-${String.fromCharCode(92)}\nx=word]',
        r'[data-x=word \69 extra]',
        r'[data-x \69]',
        '[data-x/**/=word]',
      ]) {
        for (final selector in ['p$attribute', 'p:not($attribute)']) {
          expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
          final source = '$selector{font-weight:bold}';
          final printer = FlowCssPrinter();
          parseFlowCssStyleSheet(source).visit(printer);
          for (final css in [source, printer.toString()]) {
            final document = html.parse('<style>$css</style><p>Body</p>');
            expect(
              resolveFlowCss(document, properties: {'font-weight'}),
              isEmpty,
              reason: css,
            );
          }
        }
      }
    },
  );
}
