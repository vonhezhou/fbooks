import 'package:fbooks/application/reader/flow_css.dart';
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

bool applies(String source) => flowCssSupportsApplies(
  source,
  supportsDeclaration: flowCssDeclarationSupport,
);

void main() {
  for (final (operand, matches) in <(String, List<String>)>[
    ('word', ['exact', 'dash', 'double']),
    ('"word"', ['exact', 'dash', 'double']),
    ('"wor"', []),
    ('"Word"', ['upper']),
    ('""', ['empty', 'leading']),
    ('"word-part"', ['dash']),
    ('"word-"', ['double']),
    ('"word part"', ['space']),
    ('"urn:word]#fake.fake"', ['punct']),
  ]) {
    test(
      'dash attribute selector matches exact or hyphen prefix: $operand',
      () {
        final selector = 'p/**/[data-kind|=$operand]';
        expect(flowCssSupportsSelector(selector), isTrue);
        expect(applies('selector($selector)'), isTrue);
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
          final document = html.parse(
            '''<style>$source</style>
          <p id="exact" data-kind="word">A</p><p id="dash" data-kind="word-part">B</p>
          <p id="double" data-kind="word--part">C</p><p id="joined" data-kind="wordpart">D</p>
          <p id="upper" data-kind="Word">E</p><p id="empty" data-kind="">F</p>
          <p id="leading" data-kind="-part">G</p><p id="space" data-kind="word part">H</p>
          <p id="punct" data-kind="urn:word]#fake.fake-more">I</p><p id="absent">J</p>''',
          );
          final styles = resolveFlowCss(document, properties: {'font-weight'});
          expect(
            [
              for (final p in document.querySelectorAll('p'))
                if (styles[p]?['font-weight'] == 'bold') p.id,
            ],
            matches,
            reason: source,
          );
        }
      },
    );
  }

  for (final (selector, ids) in <(String, List<String>)>[
    ('p', ['a', 'b', 'c']),
    ('*', ['a', 'b', 'c']),
    ('#a', ['a']),
    ('.note', ['a', 'b']),
    ('p.note[data-kind="two words"]', ['a']),
    ('section p', ['a', 'b', 'c']),
    ('section > p', ['a', 'b']),
    ('p + p', ['b']),
    ('p ~ p', ['b']),
    ('[data-kind]', ['a']),
    ('[data-kind="two words"]', ['a']),
    ('[data-bar="a|b"]', ['a']),
    ('p[data-kind=abc]', []),
    (' p ', ['a', 'b', 'c']),
    ('p/**/.note', ['a', 'b']),
    (r'p/*: \ */.note', ['a', 'b']),
    ('section/**/ p', ['a', 'b', 'c']),
    ('section /**/p', ['a', 'b', 'c']),
    ('section/**/>/**/p', ['a', 'b']),
    ('p/**/+/**/p', ['b']),
    ('p/**/~/**/p', ['b']),
    ('.note/**/[data-kind]', ['a']),
    ('/* lead */ p/**/.note /* tail */', ['a', 'b']),
    ('[data-url="urn:value"]', ['a']),
    ('p/**/[data-url="urn:value"]', ['a']),
    ('[data-punct="]#fake.fake"]', ['a']),
    ('[data-operators="a > b + c ~ d,#x"]', ['a']),
    ('[data-kind="font-weight:bold"]', []),
    ('[data-other="x[y]"]', []),
    ('p:first-child', ['a', 'c']),
    ('p:last-child', ['c']),
    ('p:only-child', ['c']),
    ('p:FIRST-CHILD', ['a', 'c']),
    ('p/**/:LAST-CHILD', ['c']),
    ('p.note:first-child', ['a']),
    ('p:first-child:last-child', ['c']),
  ]) {
    test('supported selector has actual cascade semantics: $selector', () {
      expect(flowCssSupportsSelector(selector), isTrue);
      expect(applies('selector($selector)'), isTrue);
      final document = html.parse('''<style>
        @supports selector($selector) {$selector {font-weight:bold}}
      </style><section>
        <p id="a" class="note" data-kind="two words" data-bar="a|b" data-url="urn:value" data-punct="]#fake.fake" data-operators="a > b + c ~ d,#x">Alpha</p>
        <p id="b" class="note">Beta</p><div><p id="c">Gamma</p></div>
      </section>''');
      final styles = resolveFlowCss(document, properties: {'font-weight'});
      expect([
        for (final p in document.querySelectorAll('p'))
          if (styles[p]?['font-weight'] == 'bold') p.id,
      ], ids);
    });
  }

  test(
    'function keywords and boolean combinations preserve their identities',
    () {
      expect(applies('SELECTOR(p.note)'), isTrue);
      expect(applies(r'selec\74 or(p.note)'), isTrue);
      expect(applies('not selector(:hover)'), isTrue);
      expect(applies('selector(p) and (font-weight:bold)'), isTrue);
      expect(applies('selector(p) or future()'), isTrue);
      expect(applies('selector(p) or (display:grid)'), isFalse);
      expect(applies('selector(p)and(font-weight:bold)'), isFalse);
      expect(applies('selector(p) trailing'), isFalse);
      expect(applies('not selector([bad)'), isFalse);
    },
  );

  test('unassessed namespaces and budgets cannot be negated into support', () {
    for (final selector in [
      'svg|p',
      '[x|href]',
      '*|p',
      '.x' * 257,
      'p${' ' * 4096}',
    ]) {
      expect(flowCssSupportsSelector(selector), isNull, reason: selector);
      expect(applies('not selector($selector)'), isFalse, reason: selector);
      expect(applies('selector(p) or selector($selector)'), isFalse);
    }
  });

  test('unsupported or partially parsed selectors never report support', () {
    for (final selector in [
      '',
      'p,div',
      ':hover',
      ':is(p, :unknown)',
      'p::before',
      ':root',
      ':empty',
      ':first-of-type',
      ':last-of-type',
      ':only-of-type',
      ':nth-child(2)',
      ':first-child()',
      r'.n\6f te',
      '[data-kind~=word]',
      '[data-kind^=word]',
      '[data-kind\$=word]',
      '[data-kind*=word]',
      '[data-kind="A" i]',
      'col || td',
      '> p',
      'p >',
      'p > > span',
      'p..note',
      '#123',
      '[]',
      '[data-kind=]',
      '[data-kind==word]',
      'p{}',
      'p;div',
      '&',
    ]) {
      expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
      // Balanced but unsupported feature syntax is false; component damage is
      // validated independently before invoking this feature parser.
      expect(applies('selector($selector)'), isFalse, reason: selector);
    }
  });

  test('feature parsing never invokes a declaration callback', () {
    var calls = 0;
    expect(
      flowCssSupportsApplies(
        'selector(p[data-kind="font-weight:bold"])',
        supportsDeclaration: (_, _) {
          calls++;
          return true;
        },
      ),
      isTrue,
    );
    expect(calls, 0);
  });

  test('quoted punctuation cannot create selector specificity', () {
    final document = html.parse('''<style>
      #a{font-weight:bold}
      p[data-value="]#fake.fake"]{font-weight:normal}
      p[data-value="]#fake.fake"]{font-style:italic}
      p.note{font-style:normal}
    </style><p id="a" class="note" data-value="]#fake.fake">Alpha</p>''');
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    final p = document.querySelector('p')!;
    expect(styles[p]?['font-weight'], 'bold');
    expect(styles[p]?['font-style'], 'normal');
  });

  test(
    'unresolved namespace prefixes are ignored while wildcard matching remains',
    () {
      final document = html.parse('''<style>
      #a{font-weight:bold}
      x|p{font-weight:normal}
      *|p{font-style:italic}
    </style><p id="a">Alpha</p>''');
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      final p = document.querySelector('p')!;
      expect(styles[p]?['font-weight'], 'bold');
      expect(styles[p]?['font-style'], 'italic');
    },
  );

  test('specificity comes from AST nodes and survives clone and printing', () {
    for (final (selector, expected) in <(String, List<int>)>[
      ('#a.note[data-x="]#fake.fake"] > p *', [0, 1, 2, 1]),
      ('section .note[data-x="a > b"] > p', [0, 0, 2, 2]),
      ('p/*#fake.fake*/.note', [0, 0, 1, 1]),
      ('p:FIRST-CHILD:ONLY-CHILD', [0, 0, 2, 1]),
      ('p[data-kind|="urn:word]#fake.fake"]', [0, 0, 1, 1]),
    ]) {
      final rule =
          parseFlowCssStyleSheet('$selector{font-weight:bold}').topLevels.single
              as css.RuleSet;
      expect(
        flowCssSelectorSpecificity(rule.selectorGroup!.selectors.single),
        expected,
      );
      expect(
        flowCssSelectorSpecificity(
          rule.clone().selectorGroup!.selectors.single,
        ),
        expected,
      );
      final printer = FlowCssPrinter();
      rule.visit(printer);
      final reparsed =
          parseFlowCssStyleSheet(printer.toString()).topLevels.single
              as css.RuleSet;
      expect(
        flowCssSelectorSpecificity(reparsed.selectorGroup!.selectors.single),
        expected,
      );
    }
  });

  test('comments do not affect specificity or join separate type tokens', () {
    final document = html.parse(
      '''<style>
      #a{font-weight:bold}
      p/*#fake#fake*/.note{font-weight:normal}
      section/**/p{font-weight:900}
    </style><section><p id="a" class="note">Alpha</p><p class="note">Beta</p></section>''',
    );
    final styles = resolveFlowCss(document, properties: {'font-weight'});
    final paragraphs = document.querySelectorAll('p');
    expect(styles[paragraphs.first]?['font-weight'], 'bold');
    expect(styles[paragraphs.last]?['font-weight'], 'normal');
    expect(flowCssSupportsSelector('section/**/p'), isFalse);
    expect(flowCssSupportsSelector('.note/**/p'), isFalse);
  });

  test('printing and cloning preserve comment token boundaries', () {
    for (final source in [
      'p/**/.note{font-weight:bold}',
      'section /**/p{font-weight:bold}',
      'p/**/>/**/span{font-weight:bold}',
      'p/**/span{font-weight:bold}',
    ]) {
      final sheet = parseFlowCssStyleSheet(source);
      final printer = FlowCssPrinter();
      sheet.visit(printer);
      final clone = FlowCssPrinter();
      sheet.clone().visit(clone);
      expect(clone.toString(), printer.toString());
      final document = html.parse('''<style>${printer.toString()}</style>
        <section><p class="note"><span>Alpha</span></p></section>''');
      final styles = resolveFlowCss(document, properties: {'font-weight'});
      final p = document.querySelector('p')!;
      final span = document.querySelector('span')!;
      expect(
        styles[p]?['font-weight'] == 'bold',
        source.startsWith('section ') || source.startsWith('p/**/.'),
      );
      expect(
        styles[span]?['font-weight'] == 'bold',
        source.startsWith('p/**/>'),
      );
    }
  });

  test('comment normalization preserves unsupported atoms and bounds', () {
    expect(flowCssSupportsSelector('[data-kind="a/*b"]'), isFalse);
    expect(flowCssSupportsSelector('p./**/note'), isFalse);
    expect(flowCssSupportsSelector('p/**/:hover'), isFalse);
    final source = 'p/*${'x' * 65536}*/.note{font-weight:bold}';
    final document = html.parse(
      '<style>$source</style><p class="note">Text</p>',
    );
    expect(resolveFlowCss(document, properties: {'font-weight'}), isEmpty);
    expect(document.body!.text, 'Text');
  });
}
