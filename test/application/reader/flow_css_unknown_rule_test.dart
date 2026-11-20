import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test(
    'unknown at rules in declaration lists retain surrounding declarations',
    () {
      _check(
        'p{font-style:italic;@future{font-style:normal}font-weight:bold}',
        {'font-style': 'italic', 'font-weight': 'bold'},
      );
    },
  );
  test('unknown at rules consume complete preludes and blocks without losing later styles', () {
    _check(
      '''
      p{font-style:italic}
      @future (a;b) [token{nested}] {p{font-weight:normal} --value:"}";}
      @future-statement value;
      p{font-weight:bold}
    ''',
      {'font-style': 'italic', 'font-weight': 'bold'},
    );
  });

  test('unknown block rules retain supported group neighbors and decoded keyword identity', () {
    _check(
      r'''
      @media screen {
        p{font-style:italic}
        @f\75 ture {p{font-style:normal}}
        @supports (font-weight:bold) {
          @FUTURE {p{font-style:normal}}
          p{font-weight:bold}
        }
      }
    ''',
      {'font-style': 'italic', 'font-weight': 'bold'},
    );
  });

  test('damaged descriptor rule names do not consume later ordinary rules', () {
    _check(
      '@font-\u000bface{font-family:X;src:url(bad.ttf)}p{font-style:italic}',
      {'font-style': 'italic'},
    );
  });
}

void _check(String source, Map<String, String> expected) {
  final sheet = parseFlowCssStyleSheet(source);
  final printed = FlowCssPrinter();
  sheet.visit(printed);
  final cloned = FlowCssPrinter();
  sheet.clone().visit(cloned);
  for (final css in [source, printed.toString(), cloned.toString()]) {
    final document = html.parse('<style>$css</style><p>Text</p>');
    expect(
      resolveFlowCss(
        document,
        properties: {'font-style', 'font-weight'},
      )[document.querySelector('p')],
      expected,
      reason: css,
    );
  }
}
