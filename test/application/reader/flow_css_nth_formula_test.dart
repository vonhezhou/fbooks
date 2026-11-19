import 'package:fbooks/application/reader/flow_css_nth_formula.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (source, indices) in <(String, List<int>)>[
    ('odd', [1, 3, 5, 7, 9, 11]),
    ('\t EVEN\r\n', [2, 4, 6, 8, 10, 12]),
    ('n', [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
    ('+n', [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
    ('-n', []),
    ('n+3', [3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
    ('-n + 3', [1, 2, 3]),
    ('2n+1', [1, 3, 5, 7, 9, 11]),
    ('-2n+5', [1, 3, 5]),
    ('3n-2', [1, 4, 7, 10]),
    ('0n+4', [4]),
    ('4', [4]),
    ('+4', [4]),
    ('-4', []),
    ('0', []),
    (' n- 2 ', [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
    ('2n - 1', [1, 3, 5, 7, 9, 11]),
  ]) {
    test('An+B sequence $source has positive indices and round trips', () {
      final formula = parseFlowCssNthFormula(source)!;
      expect([
        for (var i = 1; i <= 12; i++)
          if (formula.matches(i)) i,
      ], indices);
      expect(formula.matches(0), isFalse);
      expect(formula.matches(-1), isFalse);
      final printed = parseFlowCssNthFormula(formula.css)!;
      expect(printed.a, formula.a);
      expect(printed.b, formula.b);
      expect(printed.css, formula.css);
    });
  }

  test('malformed and deferred formula shapes do not become a sequence', () {
    for (final source in [
      '',
      '2 n',
      '+ n',
      '--n',
      'n + -1',
      'n+-1',
      'n--1',
      '1.0',
      '1e2',
      '2.0n',
      '2n+.5',
      'n of .x',
      '2 of p',
      'odd trailing',
      'n/*comment*/+1',
      r'\6e +1',
      '٢n+1',
      'n\u00a0+1',
      '\u00a0odd',
      'n\u0000',
      'n\u2028',
      '2\u2029',
    ]) {
      expect(parseFlowCssNthFormula(source), isNull, reason: source);
    }
  });

  test(
    'large coefficients and offsets retain exact signs and avoid overflow',
    () {
      final big = '1${'0' * 100}';
      final increasing = parseFlowCssNthFormula('${big}n+1')!;
      expect(increasing.matches(1), isTrue);
      expect(increasing.matches(2), isFalse);
      final decreasing = parseFlowCssNthFormula('-${big}n+$big')!;
      expect(decreasing.matches(1), isFalse);
      expect(parseFlowCssNthFormula(big)!.matches(1), isFalse);
      expect(parseFlowCssNthFormula('-${big}n+3')!.matches(3), isTrue);
    },
  );

  test('formula source has an explicit bound before integer parsing', () {
    expect(parseFlowCssNthFormula('1' * 4096), isNotNull);
    expect(parseFlowCssNthFormula('1' * 4097), isNull);
    expect(parseFlowCssNthFormula('${' ' * 4096}n'), isNull);
  });
}
