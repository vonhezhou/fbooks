import 'package:fbooks/application/reader/flow_counter_style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'padding counts grapheme clusters of representation and negative affixes',
    () {
      const accented = FlowCounterStyle(
        system: FlowCounterSystem.cyclic,
        symbols: ['e\u0301'],
        padWidth: 3,
        padSymbol: '0',
      );
      expect(accented.representation(1), '00e\u0301');
      const family = FlowCounterStyle(
        system: FlowCounterSystem.cyclic,
        symbols: ['👨‍👩‍👧‍👦'],
        padWidth: 3,
        padSymbol: '0',
      );
      expect(family.representation(1), '00👨‍👩‍👧‍👦');
      const signed = FlowCounterStyle(
        system: FlowCounterSystem.numeric,
        symbols: ['0', '1'],
        negativePrefix: '🇬🇧',
        negativeSuffix: '',
        padWidth: 4,
        padSymbol: '0',
      );
      expect(signed.representation(-1), '🇬🇧001');
      const paired = FlowCounterStyle(
        system: FlowCounterSystem.numeric,
        symbols: ['0', '1'],
        negativePrefix: '(',
        negativeSuffix: ')',
        padWidth: 4,
        padSymbol: '0',
      );
      expect(paired.representation(-1), '(01)');
    },
  );
  test(
    'padding uses copies rather than the grapheme width of the pad symbol',
    () {
      const style = FlowCounterStyle(
        system: FlowCounterSystem.fixed,
        symbols: ['a'],
        padWidth: 4,
        padSymbol: 'xy',
      );
      expect(style.representation(1), 'xyxyxya');
    },
  );
  test(
    'padding budgets terminate huge widths and preserve empty pad symbols',
    () {
      const huge = FlowCounterStyle(
        system: FlowCounterSystem.cyclic,
        symbols: ['a'],
        padWidth: 9223372036854775807,
        padSymbol: 'x',
      );
      expect(huge.representation(1), isNull);
      const empty = FlowCounterStyle(
        system: FlowCounterSystem.cyclic,
        symbols: ['a'],
        padWidth: 9223372036854775807,
        padSymbol: '',
      );
      expect(empty.representation(1), 'a');
      const boundary = FlowCounterStyle(
        system: FlowCounterSystem.cyclic,
        symbols: ['a'],
        padWidth: 60,
        padSymbol: '😀',
      );
      expect(boundary.representation(1), '${'😀' * 59}a');
    },
  );
  test(
    'cyclic counters include zero and negative values without negative affixes',
    () {
      const style = FlowCounterStyle(
        system: FlowCounterSystem.cyclic,
        symbols: ['a', 'b', 'c'],
      );
      expect(
        [
          for (final n in [-2, -1, 0, 1, 2, 3, 4]) style.representation(n),
        ],
        ['a', 'b', 'c', 'a', 'b', 'c', 'a'],
      );
      expect(style.representation(-9223372036854775808), 'a');
    },
  );
  test(
    'fixed counters use signed first symbol with safe extreme arithmetic',
    () {
      const style = FlowCounterStyle(
        system: FlowCounterSystem.fixed,
        firstSymbol: -1,
        symbols: ['left', 'middle', 'right'],
      );
      expect(
        [
          for (final n in [-2, -1, 0, 1, 2]) style.representation(n),
        ],
        [null, 'left', 'middle', 'right', null],
      );
      expect(style.representation(9223372036854775807), isNull);
      const lowest = FlowCounterStyle(
        system: FlowCounterSystem.fixed,
        firstSymbol: -9223372036854775808,
        symbols: ['first', 'second'],
      );
      expect(lowest.representation(-9223372036854775808), 'first');
      expect(lowest.representation(9223372036854775807), isNull);
    },
  );
  test('symbolic repetition differs from alphabetic carrying', () {
    const symbolic = FlowCounterStyle(
      system: FlowCounterSystem.symbolic,
      symbols: ['A', 'B'],
    );
    const alphabetic = FlowCounterStyle(
      system: FlowCounterSystem.alphabetic,
      symbols: ['A', 'B'],
    );
    expect(
      [for (var n = 1; n <= 6; n++) symbolic.representation(n)],
      ['A', 'B', 'AA', 'BB', 'AAA', 'BBB'],
    );
    expect(
      [for (var n = 1; n <= 6; n++) alphabetic.representation(n)],
      ['A', 'B', 'AA', 'AB', 'BA', 'BB'],
    );
    expect(alphabetic.representation(0), isNull);
  });
  test(
    'numeric radix supports zero, multi-character symbols and minimum integer',
    () {
      const binary = FlowCounterStyle(
        system: FlowCounterSystem.numeric,
        symbols: ['zero', 'one'],
      );
      expect(binary.representation(0), 'zero');
      expect(binary.representation(-5), '-onezeroone');
      const decimal = FlowCounterStyle(
        system: FlowCounterSystem.numeric,
        symbols: ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'],
      );
      expect(
        decimal.representation(-9223372036854775808),
        '-9223372036854775808',
      );
    },
  );
  test(
    'explicit disjoint ranges enable paired negative affixes and omit gaps',
    () {
      const style = FlowCounterStyle(
        system: FlowCounterSystem.alphabetic,
        symbols: ['a', 'b'],
        negativePrefix: '(',
        negativeSuffix: ')',
        ranges: [(null, -1), (2, 4)],
      );
      expect(style.representation(-3), '(aa)');
      expect(style.representation(0), isNull);
      expect(style.representation(1), isNull);
      expect(style.representation(4), 'ab');
      expect(style.representation(5), isNull);
    },
  );
  test('additive greedy failure falls back instead of inventing another decomposition', () {
    const style = FlowCounterStyle(
      system: FlowCounterSystem.additive,
      additiveSymbols: [(3, 'a'), (2, 'b'), (0, 'zero')],
    );
    expect(style.representation(0), 'zero');
    expect(style.representation(4), isNull);
    expect(style.representation(5), 'ab');
    expect(style.representation(-5), isNull);
  });
  test('invalid symbol counts, order and ranges do not define styles', () {
    for (final style in [
      const FlowCounterStyle(system: FlowCounterSystem.numeric, symbols: ['a']),
      const FlowCounterStyle(system: FlowCounterSystem.alphabetic, symbols: []),
      const FlowCounterStyle(system: FlowCounterSystem.fixed),
      const FlowCounterStyle(
        system: FlowCounterSystem.additive,
        additiveSymbols: [(2, 'a'), (2, 'b')],
      ),
      const FlowCounterStyle(
        system: FlowCounterSystem.additive,
        additiveSymbols: [(-1, 'a')],
      ),
      const FlowCounterStyle(
        system: FlowCounterSystem.cyclic,
        symbols: ['a'],
        ranges: [(2, 1)],
      ),
    ]) {
      expect(style.isValid, isFalse);
      expect(style.representation(1), isNull);
    }
  });
  test('representation budget counts Unicode code points and checks before repetition', () {
    const style = FlowCounterStyle(
      system: FlowCounterSystem.symbolic,
      symbols: ['😀'],
    );
    expect(style.representation(60), '😀' * 60);
    expect(style.representation(61), isNull);
    expect(style.representation(9223372036854775807), isNull);
    const empty = FlowCounterStyle(
      system: FlowCounterSystem.symbolic,
      symbols: [''],
    );
    expect(empty.representation(9223372036854775807), '');
    const additive = FlowCounterStyle(
      system: FlowCounterSystem.additive,
      additiveSymbols: [(1, 'x')],
    );
    expect(additive.representation(9223372036854775807), isNull);
  });
}
