import 'package:fbooks/application/reader/flow_counter_style.dart';
import 'package:fbooks/application/reader/flow_counter_symbol_style.dart';
import 'package:fbooks/application/reader/flow_counter_symbols.dart';
import 'package:flutter_test/flutter_test.dart';

const _image = FlowCounterImageSymbol('images/a.png');
final _a = FlowCounterSymbols([_image]);
final _b = FlowCounterSymbols.text('B');

FlowCounterSymbolStyle _style(FlowCounterSystem system) =>
    FlowCounterSymbolStyle(
      system: system,
      symbolValues: [_a, _b],
      additiveSymbolValues: [
        (3, _a),
        (1, _b),
        (0, FlowCounterSymbols.text('Z')),
      ],
    );

List<String>? _labels(FlowCounterSymbols? value) => value?.symbols
    .map(
      (symbol) => switch (symbol) {
        FlowCounterTextSymbol() => 't:${symbol.text}',
        FlowCounterImageSymbol() => 'i:${symbol.reference}',
      },
    )
    .toList();

void main() {
  test('adjacent text preserves grapheme clusters without crossing images', () {
    const operations = FlowCounterSymbolOperations();
    final joined = operations.concatenate(
      FlowCounterSymbols.text('e'),
      FlowCounterSymbols.text('\u0301'),
    );
    expect(joined.plainText, 'e\u0301');
    expect(joined.units, 2);
    expect(joined.characters, 1);
    final family = operations.concatenate(
      FlowCounterSymbols.text('👩\u200d'),
      FlowCounterSymbols.text('👩'),
    );
    expect(family.characters, 1);
    final mixed = FlowCounterSymbols([
      const FlowCounterTextSymbol('e'),
      _image,
      const FlowCounterTextSymbol('\u0301'),
    ]);
    expect(mixed.characters, 3);
    expect(mixed.units, 3);
    expect(mixed.plainText, isNull);
    expect(FlowCounterSymbols.text('').symbols, isEmpty);
  });

  test('image identities and literal references remain separate from text', () {
    const reference = r'''images/quote"\file.png''';
    const image = FlowCounterImageSymbol(reference);
    final value = FlowCounterSymbols([
      const FlowCounterTextSymbol('images/quote'),
      image,
    ]);
    expect(identical(value.symbols.last, image), isTrue);
    expect((value.symbols.last as FlowCounterImageSymbol).reference, reference);
    expect(value.plainText, isNull);
  });

  test('symbol sequences retain immutable snapshots', () {
    final input = <FlowCounterSymbol>[_image];
    final value = FlowCounterSymbols(input);
    input.clear();
    expect(value.symbols, [_image]);
    expect(() => value.symbols.clear(), throwsUnsupportedError);
    expect(FlowCounterSymbols.empty.plainText, '');
  });

  for (final (system, value, expected)
      in <(FlowCounterSystem, int, List<String>)>[
        (FlowCounterSystem.cyclic, -1, ['i:images/a.png']),
        (FlowCounterSystem.fixed, 2, ['t:B']),
        (
          FlowCounterSystem.symbolic,
          5,
          ['i:images/a.png', 'i:images/a.png', 'i:images/a.png'],
        ),
        (FlowCounterSystem.numeric, 5, ['t:B', 'i:images/a.png', 't:B']),
        (FlowCounterSystem.alphabetic, 5, ['t:B', 'i:images/a.png']),
        (FlowCounterSystem.additive, 5, ['i:images/a.png', 't:BB']),
      ]) {
    test('mixed $system uses the shared bounded algorithm', () {
      final style = _style(system);
      expect(style.isValid, isTrue);
      expect(_labels(style.symbolRepresentation(value)), expected);
      expect(
        style.representation(value),
        system == FlowCounterSystem.fixed ? 'B' : isNull,
      );
    });
  }

  test(
    'text descriptor overrides retain mixed symbols and typed inheritance',
    () {
      final style = _style(FlowCounterSystem.numeric).copyWith(
        negativePrefix: '(',
        negativeSuffix: ')',
        padWidth: 6,
        padSymbol: '0',
        prefix: '[',
        suffix: ']',
        fallback: 'lower-alpha',
        ranges: [(null, 10)],
      );
      expect(_labels(style.symbolRepresentation(-2)), [
        't:(00B',
        'i:images/a.png',
        't:)',
      ]);
      expect(style.representation(-1), '(000B)');
      expect(style.representation(-2), isNull);
      expect(style.symbolRepresentation(11), isNull);
      expect(style.prefix, '[');
      expect(style.suffix, ']');
      expect(style.fallback, 'lower-alpha');
      expect(
        identical(style.symbolValues.first.symbols.single, _image),
        isTrue,
      );
    },
  );

  test('images count once while expansion and padding remain bounded', () {
    final style = FlowCounterSymbolStyle(
      system: FlowCounterSystem.symbolic,
      symbolValues: [_a],
    );
    expect(style.symbolRepresentation(60)!.units, 60);
    expect(style.symbolRepresentation(61), isNull);
    expect(style.symbolRepresentation(1000000000000), isNull);
    expect(
      style.copyWith(padWidth: 61, padSymbol: '0').symbolRepresentation(1),
      isNull,
    );
    final longReference = FlowCounterSymbols([
      FlowCounterImageSymbol('x' * 100000),
    ]);
    expect(longReference.units, 1);
    expect(longReference.characters, 1);
    expect(longReference.plainText, isNull);
  });
}
