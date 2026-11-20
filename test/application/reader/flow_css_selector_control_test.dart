import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('raw non printable selector list discards the entire rule and retains following rules', () {
    _check('p,.bad\u000bname{font-weight:bold}p{font-style:italic}', {
      'font-style': 'italic',
    });
  });

  test(
    'invalid selector after protected tokens recovers within a supports group',
    () {
      _check(
        '@supports (font-weight:bold){'
        'p{text-decoration-line:underline}'
        'p.\\6e ote\u000b.other{font-weight:bold}'
        'p{font-style:italic}}p{font-family:serif}',
        {
          'text-decoration-line': 'underline',
          'font-style': 'italic',
          'font-family': 'serif',
        },
      );
    },
  );

  test('selector comments, strings and escaped controls retain valid identities', () {
    const source =
        '.note/* comment\u000b */{font-weight:bold}'
        '.note[data-key="a\u000bb"]{font-style:italic}'
        '.raw\\\u000bname{text-decoration-line:underline}';
    final document = html.parse(
      '<style>$source</style><p id="note" class="note" data-key="a\u000bb">Note</p><p id="raw" class="raw\u000bname">Raw</p>',
    );
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style', 'text-decoration-line'},
    );
    expect(styles[document.getElementById('note')], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(styles[document.getElementById('raw')], {
      'text-decoration-line': 'underline',
    });
  });
}

void _check(String source, Map<String, String> expected) {
  final sheet = parseFlowCssStyleSheet(source);
  final printed = FlowCssPrinter();
  sheet.visit(printed);
  final cloned = FlowCssPrinter();
  sheet.clone().visit(cloned);
  for (final css in [source, printed.toString(), cloned.toString()]) {
    final document = html.parse('<style>$css</style><p class="note">Text</p>');
    expect(
      resolveFlowCss(
        document,
        properties: {
          'font-weight',
          'font-style',
          'text-decoration-line',
          'font-family',
        },
      )[document.querySelector('p')],
      expected,
      reason: css,
    );
    expect(document.body!.text, 'Text');
  }
}
