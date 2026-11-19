import 'package:characters/characters.dart';
import 'package:fbooks/application/reader/flow_counter_algorithm.dart';

sealed class FlowCounterSymbol {
  const FlowCounterSymbol();
}

class FlowCounterTextSymbol extends FlowCounterSymbol {
  const FlowCounterTextSymbol(this.text);
  final String text;
}

/// 已解析的 CSS 引用；本层不解码 URI、不读取或验证资源是否存在。
class FlowCounterImageSymbol extends FlowCounterSymbol {
  const FlowCounterImageSymbol(this.reference);
  final String reference;
}

/// 相邻文字合并后再度量字素，图像以独立的一份符号身份保留。
class FlowCounterSymbols {
  const FlowCounterSymbols._(this.symbols);
  static const empty = FlowCounterSymbols._([]);

  factory FlowCounterSymbols(Iterable<FlowCounterSymbol> symbols) {
    final result = <FlowCounterSymbol>[];
    var text = StringBuffer();
    void flush() {
      if (text.isNotEmpty) result.add(FlowCounterTextSymbol(text.toString()));
      text = StringBuffer();
    }

    for (final symbol in symbols) {
      switch (symbol) {
        case FlowCounterTextSymbol():
          text.write(symbol.text);
        case FlowCounterImageSymbol():
          flush();
          result.add(symbol);
      }
    }
    flush();
    return result.isEmpty
        ? empty
        : FlowCounterSymbols._(List.unmodifiable(result));
  }

  factory FlowCounterSymbols.text(String value) =>
      FlowCounterSymbols([FlowCounterTextSymbol(value)]);

  final List<FlowCounterSymbol> symbols;

  int get units => symbols.fold(
    0,
    (count, symbol) =>
        count +
        switch (symbol) {
          FlowCounterTextSymbol() => symbol.text.runes.length,
          FlowCounterImageSymbol() => 1,
        },
  );

  int get characters => symbols.fold(
    0,
    (count, symbol) =>
        count +
        switch (symbol) {
          FlowCounterTextSymbol() => symbol.text.characters.length,
          FlowCounterImageSymbol() => 1,
        },
  );

  String? get plainText =>
      symbols.any((symbol) => symbol is FlowCounterImageSymbol)
      ? null
      : symbols.isEmpty
      ? ''
      : (symbols.single as FlowCounterTextSymbol).text;
}

class FlowCounterSymbolOperations
    implements FlowCounterOperations<FlowCounterSymbols> {
  const FlowCounterSymbolOperations();
  @override
  FlowCounterSymbols get empty => FlowCounterSymbols.empty;
  @override
  int units(FlowCounterSymbols value) => value.units;
  @override
  int characters(FlowCounterSymbols value) => value.characters;
  @override
  FlowCounterSymbols concatenate(
    FlowCounterSymbols left,
    FlowCounterSymbols right,
  ) => FlowCounterSymbols([...left.symbols, ...right.symbols]);
  @override
  FlowCounterSymbols repeat(FlowCounterSymbols value, int count) =>
      FlowCounterSymbols([
        for (var index = 0; index < count; index++) ...value.symbols,
      ]);
}
