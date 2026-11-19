import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (operator, operand, ids) in <(String, String, List<String>)>[
    ('~=', 'beta', ['a', 'b']),
    ('~=', 'delta', ['b']),
    ('~=', 'echo', ['b']),
    ('~=', 'BETA', ['d']),
    ('~=', '', []),
    ('~=', 'alpha beta', []),
    ('~=', 'alpha\u00a0beta', ['g']),
    ('^=', 'alpha', ['a', 'b', 'c', 'g']),
    ('^=', 'beta', ['f']),
    ('^=', '', []),
    (r'$=', 'beta', ['a', 'g']),
    (r'$=', 'echo', ['b']),
    (r'$=', '', []),
    ('*=', 'beta', ['a', 'b', 'f', 'g']),
    ('*=', ' > b]', ['h']),
    ('*=', '', []),
  ]) {
    test(
      'attribute $operator "$operand" matches CSS values through printing',
      () {
        final selector = 'p/**/[data-value$operator"$operand"]';
        expect(flowCssSupportsSelector(selector), isTrue);
        final original =
            '@supports selector($selector) {$selector{font-weight:bold}}';
        final sheet = parseFlowCssStyleSheet(original);
        final printed = FlowCssPrinter();
        sheet.visit(printed);
        final cloned = FlowCssPrinter();
        sheet.clone().visit(cloned);
        for (final source in [
          original,
          printed.toString(),
          cloned.toString(),
        ]) {
          final document = html.parse('''<style>$source</style>
          <p id="a" data-value="alpha beta">A</p><p id="b" data-value="alpha\tbeta\ncharlie\fdelta\r echo">B</p>
          <p id="c" data-value="alphabet">C</p><p id="d" data-value="BETA">D</p>
          <p id="e" data-value="">E</p><p id="f" data-value="beta-more">F</p>
          <p id="g" data-value="alpha\u00a0beta">G</p><p id="h" data-value="a > b]#fake.fake">H</p>
          <p id="missing">I</p>''');
          final styles = resolveFlowCss(document, properties: {'font-weight'});
          expect(
            [
              for (final p in document.querySelectorAll('p'))
                if (styles[p]?['font-weight'] == 'bold') p.id,
            ],
            ids,
            reason: source,
          );
        }
      },
    );
  }

  for (final (selector, ids) in <(String, List<String>)>[
    ('section[data-x~=yes] p', ['a', 'b', 'c']),
    ('section[data-x~=yes] > p', ['a', 'b']),
    ('p[data-x~=yes] + p', ['b']),
    ('p[data-x~=yes] ~ p', ['b']),
    ('section[data-x~=yes] > div > p[data-x^=y]', ['c']),
    ('section[data-x~=yes] div p[data-x*=e]:ONLY-CHILD', ['c']),
    ('section[data-x~=yes] section p', []),
    ('section[data-x~=yes] > section > p', []),
    ('section[data-x~=no] > section[data-x~=yes] p', ['a', 'b', 'c']),
    ('p[data-x~=yes][data-x^=yes].note:first-child', ['a', 'c']),
  ]) {
    test(
      'attribute combinations retain relations and backtracking: $selector',
      () {
        expect(flowCssSupportsSelector(selector), isTrue);
        final document = html.parse(
          '''<style>$selector{font-weight:bold}</style>
        <section data-x="no"><section data-x="yes\tword">
          Text<!--before--><p class="note" id="a" data-x="yes\tword">A</p>
          <p id="b">B</p><div><p class="note" id="c" data-x="yes">C</p></div>
        </section><section><p id="d">D</p></section></section>''',
        );
        final styles = resolveFlowCss(document, properties: {'font-weight'});
        expect([
          for (final p in document.querySelectorAll('p'))
            if (styles[p]?['font-weight'] == 'bold') p.id,
        ], ids);
      },
    );
  }

  test(
    'empty substring conditions are supported without selecting elements',
    () {
      final document = html.parse('''<style>
      p{font-weight:bold}
      @supports selector(p[data-x^=""]) {p{font-style:italic}}
      p[data-x^=""]{font-weight:normal}
    </style><p data-x="word">Text</p>''');
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.querySelector('p')], {
        'font-weight': 'bold',
        'font-style': 'italic',
      });
    },
  );

  test(
    'descendant matching retries a farther ancestor after a failed parent',
    () {
      final document = html.parse(
        '''<style>
      section[data-x~=yes] > div p[data-x*=word]{font-weight:bold}
    </style><section data-x="yes\tword"><div><section><div><p id="target" data-x="word">Text</p></div></section></div></section>''',
      );
      expect(
        resolveFlowCss(document, properties: {'font-weight'})[document
            .getElementById('target')]?['font-weight'],
        'bold',
      );
    },
  );

  test(
    'sibling matching retries a farther sibling after a failed adjacency',
    () {
      final document = html.parse(
        '''<style>
      p[data-x~=yes] + div ~ p[data-x*=word]{font-weight:bold}
    </style><section><p data-x="yes\tword">Seed</p><div></div><span></span><div></div><p id="target" data-x="word">Text</p></section>''',
      );
      expect(
        resolveFlowCss(document, properties: {'font-weight'})[document
            .getElementById('target')]?['font-weight'],
        'bold',
      );
    },
  );

  test('attribute rules exhaust work atomically and later rules still apply', () {
    final selector = List.filled(1100, '[data-x*=a]').join();
    final document = html.parse(
      '<style>$selector{font-weight:bold}p{font-style:italic}</style>${List.filled(1000, '<p data-x="a">Text</p>').join()}',
    );
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(
      document
          .querySelectorAll('p')
          .every(
            (p) =>
                styles[p]?['font-weight'] == null &&
                styles[p]?['font-style'] == 'italic',
          ),
      isTrue,
    );
  });

  test(
    'attribute scanning charges value lengths before splitting or matching',
    () {
      final document = html.parse(
        '<style>p[data-x~=a]{font-weight:bold}p{font-style:italic}</style><p>Text</p>',
      );
      final p = document.querySelector('p')!;
      p.attributes['data-x'] = 'a' * 1048577;
      expect(
        resolveFlowCss(document, properties: {'font-weight', 'font-style'})[p],
        {'font-style': 'italic'},
      );
      expect(p.attributes['data-x']!.length, 1048577);
      expect(document.body!.text, 'Text');
    },
  );
}
