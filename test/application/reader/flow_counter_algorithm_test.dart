import 'package:fbooks/application/reader/flow_counter_algorithm.dart';
import 'package:fbooks/application/reader/flow_counter_system.dart';
import 'package:flutter_test/flutter_test.dart';

class _Operations implements FlowCounterOperations<List<int>> {
  var repeats = 0;
  @override
  List<int> get empty => const [];
  @override
  int units(List<int> value) => value.length;
  @override
  int characters(List<int> value) => value.length;
  @override
  List<int> concatenate(List<int> left, List<int> right) => [...left, ...right];
  @override
  List<int> repeat(List<int> value, int count) {
    repeats++;
    return [for (var index = 0; index < count; index++) ...value];
  }
}

FlowCounterAlgorithm<List<int>> _engine(
  FlowCounterSystem system, {
  _Operations? operations,
  List<List<int>> symbols = const [
    [1],
    [2],
  ],
  List<(int, List<int>)> additive = const [
    (3, [1]),
    (1, [2]),
    (0, [0]),
  ],
  int first = 1,
  int pad = 0,
  List<(int?, int?)> ranges = const [],
  List<int>? Function(BigInt)? algorithm,
}) => FlowCounterAlgorithm(
  system: system,
  operations: operations ?? _Operations(),
  symbols: symbols,
  additiveSymbols: additive,
  firstSymbol: first,
  negativePrefix: const [-1],
  negativeSuffix: const [-2],
  padSymbol: const [0],
  padWidth: pad,
  ranges: ranges,
  algorithm: algorithm,
);

void main() {
  for (final (system, value, expected) in [
    (FlowCounterSystem.cyclic, -1, [1]),
    (FlowCounterSystem.fixed, 2, [2]),
    (FlowCounterSystem.symbolic, 5, [1, 1, 1]),
    (FlowCounterSystem.numeric, 5, [2, 1, 2]),
    (FlowCounterSystem.alphabetic, 5, [2, 1]),
    (FlowCounterSystem.additive, 5, [1, 2, 2]),
  ]) {
    test('typed $system representation preserves symbol identities', () {
      expect(_engine(system).representation(value), expected);
    });
  }

  test('typed negative signs and pad preserve their order and width', () {
    expect(_engine(FlowCounterSystem.numeric, pad: 7).representation(-5), [
      -1,
      0,
      0,
      2,
      1,
      2,
      -2,
    ]);
    expect(_engine(FlowCounterSystem.fixed, first: -2).representation(-1), [2]);
    expect(_engine(FlowCounterSystem.numeric).representation(0), [1]);
    expect(_engine(FlowCounterSystem.additive).representation(0), [0]);
  });

  test('typed representations preserve ranges and invalid systems', () {
    expect(
      _engine(FlowCounterSystem.numeric, ranges: [(1, 3)]).representation(4),
      isNull,
    );
    expect(_engine(FlowCounterSystem.fixed).representation(3), isNull);
    expect(_engine(FlowCounterSystem.alphabetic).representation(0), isNull);
    expect(
      _engine(
        FlowCounterSystem.numeric,
        symbols: [
          [1],
        ],
      ).isValid,
      isFalse,
    );
    expect(
      _engine(
        FlowCounterSystem.additive,
        additive: [
          (1, [1]),
          (3, [2]),
        ],
      ).isValid,
      isFalse,
    );
    expect(
      _engine(FlowCounterSystem.numeric, ranges: [(3, 1)]).isValid,
      isFalse,
    );
  });

  test(
    'typed repeat budgets reject before expanding and permit empty symbols',
    () {
      final operations = _Operations();
      final repeated = _engine(
        FlowCounterSystem.symbolic,
        operations: operations,
        symbols: [
          [1],
        ],
      );
      expect(repeated.representation(60), hasLength(60));
      expect(operations.repeats, 1);
      expect(repeated.representation(1000000000000), isNull);
      expect(operations.repeats, 1);
      final empty = _engine(
        FlowCounterSystem.symbolic,
        operations: operations,
        symbols: [[]],
      );
      expect(empty.representation(1000000000000), isEmpty);
      expect(operations.repeats, 1);
      expect(
        _engine(FlowCounterSystem.numeric, pad: 61).representation(1),
        isNull,
      );
    },
  );

  test('custom typed algorithms use the same final unit budget', () {
    final style = _engine(FlowCounterSystem.numeric, algorithm: (_) => [8, 9]);
    expect(style.representation(-1), [-1, 8, 9, -2]);
    expect(
      _engine(
        FlowCounterSystem.numeric,
        algorithm: (_) => List.filled(61, 1),
      ).representation(1),
      isNull,
    );
    expect(
      _engine(
        FlowCounterSystem.numeric,
        algorithm: (_) => null,
      ).representation(1),
      isNull,
    );
  });
}
