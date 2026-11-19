import 'package:fbooks/application/reader/flow_counter_system.dart';

/// 表示单元可以是文字或有类型的图像序列；算法不生成占位字符或访问资源。
abstract interface class FlowCounterOperations<T extends Object> {
  T get empty;
  int units(T value);
  int characters(T value);
  T concatenate(T left, T right);
  T repeat(T value, int count);
}

class FlowCounterAlgorithm<T extends Object> {
  const FlowCounterAlgorithm({
    required this.system,
    required this.operations,
    required this.negativePrefix,
    required this.negativeSuffix,
    required this.padSymbol,
    this.symbols = const [],
    this.additiveSymbols = const [],
    this.firstSymbol = 1,
    this.ranges = const [],
    this.padWidth = 0,
    this.algorithm,
    this.automaticRanges,
  });

  final FlowCounterSystem system;
  final FlowCounterOperations<T> operations;
  final List<T> symbols;
  final List<(int, T)> additiveSymbols;
  final int firstSymbol;
  final T negativePrefix;
  final T negativeSuffix;
  final T padSymbol;
  final List<(int?, int?)> ranges;
  final int padWidth;
  final T? Function(BigInt)? algorithm;
  final List<(int?, int?)>? automaticRanges;

  bool get isValid {
    if (padWidth < 0) return false;
    if (ranges.any(
      (range) => range.$1 != null && range.$2 != null && range.$1! > range.$2!,
    )) {
      return false;
    }
    if (algorithm != null) return true;
    if (system == FlowCounterSystem.additive) {
      if (additiveSymbols.isEmpty) return false;
      for (var i = 0; i < additiveSymbols.length; i++) {
        final weight = additiveSymbols[i].$1;
        if (weight < 0 || i > 0 && weight >= additiveSymbols[i - 1].$1) {
          return false;
        }
      }
      return true;
    }
    return symbols.length >=
        (system == FlowCounterSystem.numeric ||
                system == FlowCounterSystem.alphabetic
            ? 2
            : 1);
  }

  bool _contains(int value) {
    final effectiveRanges = ranges.isEmpty ? automaticRanges ?? ranges : ranges;
    if (effectiveRanges.isNotEmpty) {
      return effectiveRanges.any(
        (range) =>
            (range.$1 == null || value >= range.$1!) &&
            (range.$2 == null || value <= range.$2!),
      );
    }
    return switch (system) {
      FlowCounterSystem.alphabetic || FlowCounterSystem.symbolic => value > 0,
      FlowCounterSystem.additive => value >= 0,
      _ => true,
    };
  }

  T? representation(int value) {
    if (!isValid || !_contains(value)) return null;
    final usesNegative =
        system != FlowCounterSystem.fixed && system != FlowCounterSystem.cyclic;
    final number = BigInt.from(value);
    final raw = _raw(usesNegative ? number.abs() : number);
    if (raw == null) return null;
    final negative = value < 0 && usesNegative;
    final difference =
        padWidth -
        operations.characters(raw) -
        (negative
            ? operations.characters(negativePrefix) +
                  operations.characters(negativeSuffix)
            : 0);
    final padding = difference > 0
        ? _repeat(padSymbol, BigInt.from(difference))
        : operations.empty;
    if (padding == null) return null;
    var result = operations.concatenate(padding, raw);
    if (negative) {
      result = operations.concatenate(
        operations.concatenate(negativePrefix, result),
        negativeSuffix,
      );
    }
    return _bounded(result);
  }

  T? _raw(BigInt value) {
    if (algorithm case final custom?) {
      final result = custom(value);
      return result == null ? null : _bounded(result);
    }
    switch (system) {
      case FlowCounterSystem.cyclic:
        return _bounded(
          symbols[((value - BigInt.one) % BigInt.from(symbols.length)).toInt()],
        );
      case FlowCounterSystem.fixed:
        final index = value - BigInt.from(firstSymbol);
        return index.isNegative || index >= BigInt.from(symbols.length)
            ? null
            : _bounded(symbols[index.toInt()]);
      case FlowCounterSystem.symbolic:
        if (value <= BigInt.zero) return null;
        final n = BigInt.from(symbols.length);
        return _repeat(
          symbols[((value - BigInt.one) % n).toInt()],
          (value - BigInt.one) ~/ n + BigInt.one,
        );
      case FlowCounterSystem.numeric:
      case FlowCounterSystem.alphabetic:
        if (system == FlowCounterSystem.alphabetic && value == BigInt.zero) {
          return null;
        }
        var remaining = value;
        final base = BigInt.from(symbols.length);
        var result = operations.empty;
        do {
          if (system == FlowCounterSystem.alphabetic) remaining -= BigInt.one;
          result = operations.concatenate(
            symbols[(remaining % base).toInt()],
            result,
          );
          if (operations.units(result) > 60) return null;
          remaining ~/= base;
        } while (remaining > BigInt.zero);
        return result;
      case FlowCounterSystem.additive:
        if (value == BigInt.zero) {
          return additiveSymbols.last.$1 == 0
              ? _bounded(additiveSymbols.last.$2)
              : null;
        }
        var remaining = value;
        var result = operations.empty;
        for (final (weight, symbol) in additiveSymbols) {
          if (weight == 0) continue;
          final divisor = BigInt.from(weight);
          final repeated = _repeat(symbol, remaining ~/ divisor);
          if (repeated == null) return null;
          result = operations.concatenate(result, repeated);
          if (operations.units(result) > 60) return null;
          remaining %= divisor;
          if (remaining == BigInt.zero) return result;
        }
        return null;
    }
  }

  T? _bounded(T value) => operations.units(value) <= 60 ? value : null;

  T? _repeat(T symbol, BigInt count) {
    final length = operations.units(symbol);
    if (length == 0 || count == BigInt.zero) return operations.empty;
    if (count > BigInt.from(60 ~/ length)) return null;
    return operations.repeat(symbol, count.toInt());
  }
}
