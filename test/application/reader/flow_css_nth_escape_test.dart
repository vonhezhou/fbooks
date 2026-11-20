import 'package:fbooks/application/reader/flow_css_nth_formula.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (source, a, b) in <(String, int, int)>[
    (r'\6e +1', 1, 1),
    (r'2\6e +1', 2, 1),
    (r'-2\4e +5', -2, 5),
    (r'\4f DD', 2, 1),
    (r'e\76 en', 2, 0),
    (r'\00006e-1', 1, -1),
    (r'2n\2d 1', 2, -1),
    (r'\6e \2d 1', 1, -1),
    (r'\2d n', -1, 0),
    (r'\2d n-1', -1, -1),
    (r'+\6e', 1, 0),
    (r'+/**/\6e-1', 1, -1),
    (r'2\6e-/**/1', 2, -1),
    (r'n\-1', 1, -1),
    (r'\6e-\31', 1, -1),
    ('2${String.fromCharCode(92)}6e\r\n+1', 2, 1),
  ]) {
    test(
      'An+B identifier escapes preserve coefficients and token types: $source',
      () {
        final formula = parseFlowCssNthFormula(source)!;
        expect(formula.a, BigInt.from(a));
        expect(formula.b, BigInt.from(b));
        final printed = parseFlowCssNthFormula(formula.css)!;
        expect(printed.a, formula.a);
        expect(printed.b, formula.b);
      },
    );
  }

  test('decoded identifier digits and signs cannot become number or delimiter tokens', () {
    for (final source in [
      r'\32 n',
      r'\31',
      r'\2b 2n',
      r'-\32 n',
      r'+\32 n',
      r'n+\31',
      r'n \2b 1',
      r'n/**/\2b 1',
      r'n-\+1',
      r'+ \6e',
      r'2 \6e',
      r'n\0',
      r'n\d800',
      r'n\110000',
      r'n\5c 6e',
      r'n\',
      'n${String.fromCharCode(92)}\n+1',
    ]) {
      expect(parseFlowCssNthFormula(source), isNull, reason: source);
    }
  });
}
