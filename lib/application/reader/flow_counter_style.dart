import 'package:characters/characters.dart';

enum FlowCounterSystem {
  cyclic,
  fixed,
  symbolic,
  alphabetic,
  numeric,
  additive,
}

/// 只生成正文之外的文字表示；失败返回 null，由注册表选择 fallback。
class FlowCounterStyle {
  const FlowCounterStyle({
    required this.system,
    this.symbols = const [],
    this.additiveSymbols = const [],
    this.firstSymbol = 1,
    this.negativePrefix = '-',
    this.negativeSuffix = '',
    this.prefix = '',
    this.suffix = '. ',
    this.fallback = 'decimal',
    this.ranges = const [],
    this.padWidth = 0,
    this.padSymbol = '',
    this.algorithm,
    this.automaticRanges,
  });

  final FlowCounterSystem system;
  final List<String> symbols;
  final List<(int, String)> additiveSymbols;
  final int firstSymbol;
  final String negativePrefix;
  final String negativeSuffix;
  final String prefix;
  final String suffix;
  final String fallback;
  final int padWidth;
  final String padSymbol;

  /// 复杂预定义样式的纯算法；参数已按负号规则取绝对值。
  final String? Function(BigInt)? algorithm;
  final List<(int?, int?)>? automaticRanges;

  FlowCounterStyle copyWith({
    String? negativePrefix,
    String? negativeSuffix,
    String? prefix,
    String? suffix,
    String? fallback,
    List<(int?, int?)>? ranges,
    int? padWidth,
    String? padSymbol,
  }) => FlowCounterStyle(
    system: system,
    symbols: symbols,
    additiveSymbols: additiveSymbols,
    firstSymbol: firstSymbol,
    algorithm: algorithm,
    automaticRanges: automaticRanges,
    negativePrefix: negativePrefix ?? this.negativePrefix,
    negativeSuffix: negativeSuffix ?? this.negativeSuffix,
    prefix: prefix ?? this.prefix,
    suffix: suffix ?? this.suffix,
    fallback: fallback ?? this.fallback,
    ranges: ranges ?? this.ranges,
    padWidth: padWidth ?? this.padWidth,
    padSymbol: padSymbol ?? this.padSymbol,
  );

  /// 空列表表示 auto；null 下／上界分别表示负／正无穷。
  final List<(int?, int?)> ranges;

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

  String? representation(int value) {
    if (!isValid || !_contains(value)) return null;
    final usesNegative =
        system != FlowCounterSystem.fixed && system != FlowCounterSystem.cyclic;
    final number = BigInt.from(value);
    final raw = _raw(usesNegative ? number.abs() : number);
    if (raw == null) return null;
    final negative = value < 0 && usesNegative;
    final difference =
        padWidth -
        raw.characters.length -
        (negative
            ? negativePrefix.characters.length +
                  negativeSuffix.characters.length
            : 0);
    final padding = difference > 0
        ? _repeat(padSymbol, BigInt.from(difference))
        : '';
    if (padding == null) return null;
    final result = negative
        ? '$negativePrefix$padding$raw$negativeSuffix'
        : '$padding$raw';
    return result.runes.length <= 60 ? result : null;
  }

  String? _raw(BigInt value) {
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
        var result = '';
        do {
          if (system == FlowCounterSystem.alphabetic) remaining -= BigInt.one;
          result = '${symbols[(remaining % base).toInt()]}$result';
          if (result.runes.length > 60) return null;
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
        var result = '';
        for (final (weight, symbol) in additiveSymbols) {
          if (weight == 0) continue;
          final divisor = BigInt.from(weight);
          final repeated = _repeat(symbol, remaining ~/ divisor);
          if (repeated == null) return null;
          result += repeated;
          if (result.runes.length > 60) return null;
          remaining %= divisor;
          if (remaining == BigInt.zero) return result;
        }
        return null;
    }
  }

  static String? _bounded(String value) =>
      value.runes.length <= 60 ? value : null;

  static String? _repeat(String symbol, BigInt count) {
    final length = symbol.runes.length;
    if (length == 0 || count == BigInt.zero) return '';
    if (count > BigInt.from(60 ~/ length)) return null;
    return symbol * count.toInt();
  }
}
