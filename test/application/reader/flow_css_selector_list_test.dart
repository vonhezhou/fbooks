import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final selectors in [
    'p,p.foo*',
    'p,:hover',
    'p,x|p',
    'p,,span',
    'p,',
    ',p',
    'p,.123',
    'p, > span',
    'p,p..foo',
    'p,[data-x]p',
    'p,.foo*',
    'p,p:nth-child(n+-1)',
  ]) {
    test('bad or unsupported list member rejects the whole rule: $selectors', () {
      final source = '$selectors{font-weight:bold}p{font-style:italic}';
      final sheet = parseFlowCssStyleSheet(source);
      final printer = FlowCssPrinter();
      sheet.visit(printer);
      final clone = FlowCssPrinter();
      sheet.clone().visit(clone);
      for (final css in [source, printer.toString(), clone.toString()]) {
        final document = html.parse(
          '<style>$css</style><p class="foo" data-x="yes">Text</p><span>Span</span>',
        );
        final styles = resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        );
        expect(styles[document.querySelector('p')], {
          'font-style': 'italic',
        }, reason: css);
        expect(styles[document.querySelector('span')], isNull, reason: css);
      }
    });
  }

  for (final selectors in [
    'p,span',
    'p/**/,/**/span',
    'p, p, span',
    'p[data-x="yes,word"],span',
    'p:nth-child(-n+2),span',
    'p[data-x^=YES i],span',
    '*|p,span',
  ]) {
    test(
      'valid lists preserve members and shared rule semantics: $selectors',
      () {
        final source = '$selectors{font-weight:bold}';
        final sheet = parseFlowCssStyleSheet(source);
        final printer = FlowCssPrinter();
        sheet.visit(printer);
        final clone = FlowCssPrinter();
        sheet.clone().visit(clone);
        for (final css in [source, printer.toString(), clone.toString()]) {
          final document = html.parse(
            '<style>$css</style><p data-x="yes,word">Text</p><span>Span</span>',
          );
          final styles = resolveFlowCss(document, properties: {'font-weight'});
          expect(
            styles[document.querySelector('p')]?['font-weight'],
            'bold',
            reason: css,
          );
          expect(
            styles[document.querySelector('span')]?['font-weight'],
            'bold',
            reason: css,
          );
        }
      },
    );
  }

  test('invalid groups preserve original nth and case fragments when printed', () {
    const source =
        'p:nth-child(-n+2),,p[data-x=WORD i]{font-weight:bold}p{font-style:italic}';
    final sheet = parseFlowCssStyleSheet(source);
    final printer = FlowCssPrinter();
    sheet.visit(printer);
    expect(printer.toString(), contains('p:nth-child(-n+2),,p[data-x=WORD i]'));
    final document = html.parse(
      '<style>${printer.toString()}</style><p data-x="word">Text</p>',
    );
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      )[document.querySelector('p')],
      {'font-style': 'italic'},
    );
  });

  test(
    'each matching member retains its own specificity and declaration order',
    () {
      final document = html.parse(
        '<style>#a,p{font-weight:bold}p.note{font-weight:normal}p,p.note{font-style:italic}p.note{font-style:normal}</style><p id="a" class="note">Alpha</p><p id="b" class="note">Beta</p>',
      );
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.getElementById('a')], {
        'font-weight': 'bold',
        'font-style': 'normal',
      });
      expect(styles[document.getElementById('b')], {
        'font-weight': 'normal',
        'font-style': 'normal',
      });
    },
  );
}
