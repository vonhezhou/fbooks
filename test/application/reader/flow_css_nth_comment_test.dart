import 'package:fbooks/application/reader/flow_css_nth_formula.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (source, a, b) in <(String, int, int)>[
    ('n/*comment*/+1', 1, 1),
    ('n/**/-1', 1, -1),
    ('n/**/-/**/1', 1, -1),
    ('n/**/+/**/1', 1, 1),
    ('2n/**/+1', 2, 1),
    ('-2n/**/+5', -2, 5),
    ('2n-/**/1', 2, -1),
    ('n-/**/1', 1, -1),
    ('-n-/**/1', -1, -1),
    ('+/**/n', 1, 0),
    ('+/**/n-1', 1, -1),
    ('+/**/n-/**/1', 1, -1),
    ('/*before*/odd/*after*/', 2, 1),
    ('/*before*/EVEN/*after*/', 2, 0),
    ('/*before*/+2/*after*/', 0, 2),
    ('n/* ) ]#fake.fake, url(probe.png) */+1', 1, 1),
    (r'n/* \6e /* inner */+1', 1, 1),
    ('2n/*\r\n comment */ +/**/ 1', 2, 1),
  ]) {
    test('An+B comment tokens preserve exact coefficients: $source', () {
      final formula = parseFlowCssNthFormula(source)!;
      expect(formula.a, BigInt.from(a));
      expect(formula.b, BigInt.from(b));
      final printed = parseFlowCssNthFormula(formula.css)!;
      expect(printed.a, formula.a);
      expect(printed.b, formula.b);
    });
  }

  test('comments do not join dimensions, signs, keywords or number tokens', () {
    for (final source in [
      '2/**/n',
      '-/**/2n',
      '+/**/2n',
      '-/**/n',
      '+ /**/n',
      '+/*\n*/ n',
      '+/*\n*/\nn',
      'o/**/dd',
      'od/**/d',
      'ev/**/en',
      '1/**/2',
      'n/**/1',
      'n-/**/-1',
      'n-/**/+1',
      'n/**/+/**/-1',
      '2n/**/1',
      '2n-/**/-1',
      '2n-/**/+1',
      'n/**/of/**/p',
      'n/*unterminated',
      '/*unterminated',
      '1.0/**/n',
      '1e2/**/n',
      r'n/**/\2b 1',
    ]) {
      expect(parseFlowCssNthFormula(source), isNull, reason: source);
    }
  });

  test('comments count toward the bounded formula source', () {
    final source = 'n/*${'a' * 4091}*/';
    expect(source.length, 4096);
    expect(parseFlowCssNthFormula(source), isNotNull);
    expect(parseFlowCssNthFormula('n/*${'a' * 4092}*/'), isNull);
  });
}
