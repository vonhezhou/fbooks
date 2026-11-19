import 'package:fbooks/application/reader/flow_css.dart';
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
  ]) {
    test('supported selector has actual cascade semantics: $selector', () {
      expect(flowCssSupportsSelector(selector), isTrue);
      expect(applies('selector($selector)'), isTrue);
      final document = html.parse('''<style>
        @supports selector($selector) {$selector {font-weight:bold}}
      </style><section>
        <p id="a" class="note" data-kind="two words" data-bar="a|b">Alpha</p>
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
      r'.n\6f te',
      '[data-kind~=word]',
      '[data-kind|=word]',
      '[data-kind^=word]',
      '[data-kind\$=word]',
      '[data-kind*=word]',
      '[data-kind="A" i]',
      '[data-kind="urn:value"]',
      'col || td',
      '> p',
      'p >',
      'p > > span',
      'p..note',
      'p/**/.note',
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
      isFalse,
    );
    expect(calls, 0);
  });
}
