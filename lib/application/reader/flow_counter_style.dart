import 'package:characters/characters.dart';

import 'package:fbooks/application/reader/flow_counter_algorithm.dart';
import 'package:fbooks/application/reader/flow_counter_system.dart';

export 'package:fbooks/application/reader/flow_counter_system.dart';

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

  FlowCounterAlgorithm<String> get _engine => FlowCounterAlgorithm(
    system: system,
    operations: const _StringOperations(),
    symbols: symbols,
    additiveSymbols: additiveSymbols,
    firstSymbol: firstSymbol,
    negativePrefix: negativePrefix,
    negativeSuffix: negativeSuffix,
    padSymbol: padSymbol,
    ranges: ranges,
    padWidth: padWidth,
    algorithm: algorithm,
    automaticRanges: automaticRanges,
  );

  bool get isValid => _engine.isValid;
  String? representation(int value) => _engine.representation(value);
}

class _StringOperations implements FlowCounterOperations<String> {
  const _StringOperations();
  @override
  String get empty => '';
  @override
  int units(String value) => value.runes.length;
  @override
  int characters(String value) => value.characters.length;
  @override
  String concatenate(String left, String right) => left + right;
  @override
  String repeat(String value, int count) => value * count;
}
