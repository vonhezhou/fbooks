import 'package:fbooks/application/reader/flow_counter_algorithm.dart';
import 'package:fbooks/application/reader/flow_counter_style.dart';
import 'package:fbooks/application/reader/flow_counter_symbols.dart';

/// 保留文字描述符与既有继承 API，符号／累加符号可混排文字和图像引用。
class FlowCounterSymbolStyle extends FlowCounterStyle {
  const FlowCounterSymbolStyle({
    required super.system,
    this.symbolValues = const [],
    this.additiveSymbolValues = const [],
    this.prefixValue,
    this.suffixValue,
    this.negativePrefixValue,
    this.negativeSuffixValue,
    this.padValue,
    super.firstSymbol,
    super.negativePrefix,
    super.negativeSuffix,
    super.prefix,
    super.suffix,
    super.fallback,
    super.ranges,
    super.padWidth,
    super.padSymbol,
    super.algorithm,
    super.automaticRanges,
  });

  final List<FlowCounterSymbols> symbolValues;
  final List<(int, FlowCounterSymbols)> additiveSymbolValues;
  final FlowCounterSymbols? prefixValue;
  final FlowCounterSymbols? suffixValue;
  final FlowCounterSymbols? negativePrefixValue;
  final FlowCounterSymbols? negativeSuffixValue;
  final FlowCounterSymbols? padValue;

  factory FlowCounterSymbolStyle.fromStyle(FlowCounterStyle style) =>
      style is FlowCounterSymbolStyle
      ? style
      : FlowCounterSymbolStyle(
          system: style.system,
          symbolValues: style.symbols.map(FlowCounterSymbols.text).toList(),
          additiveSymbolValues: [
            for (final (weight, text) in style.additiveSymbols)
              (weight, FlowCounterSymbols.text(text)),
          ],
          firstSymbol: style.firstSymbol,
          prefix: style.prefix,
          suffix: style.suffix,
          negativePrefix: style.negativePrefix,
          negativeSuffix: style.negativeSuffix,
          padWidth: style.padWidth,
          padSymbol: style.padSymbol,
          fallback: style.fallback,
          ranges: style.ranges,
          automaticRanges: style.automaticRanges,
          algorithm: style.algorithm,
        );

  FlowCounterSymbols get prefixSymbols =>
      prefixValue ?? FlowCounterSymbols.text(prefix);
  FlowCounterSymbols get suffixSymbols =>
      suffixValue ?? FlowCounterSymbols.text(suffix);

  FlowCounterAlgorithm<FlowCounterSymbols> get _symbolEngine =>
      FlowCounterAlgorithm(
        system: system,
        operations: const FlowCounterSymbolOperations(),
        symbols: symbolValues,
        additiveSymbols: additiveSymbolValues,
        firstSymbol: firstSymbol,
        negativePrefix:
            negativePrefixValue ?? FlowCounterSymbols.text(negativePrefix),
        negativeSuffix:
            negativeSuffixValue ?? FlowCounterSymbols.text(negativeSuffix),
        padSymbol: padValue ?? FlowCounterSymbols.text(padSymbol),
        padWidth: padWidth,
        ranges: ranges,
        automaticRanges: automaticRanges,
        algorithm: algorithm == null
            ? null
            : (number) {
                final text = algorithm!(number);
                return text == null ? null : FlowCounterSymbols.text(text);
              },
      );

  @override
  bool get isValid => _symbolEngine.isValid;

  FlowCounterSymbols? symbolRepresentation(int value) =>
      _symbolEngine.representation(value);

  /// 纯文字消费者不能泄漏图像 URI 或伪造的占位字符，继续由注册表回退。
  @override
  String? representation(int value) => symbolRepresentation(value)?.plainText;

  @override
  FlowCounterSymbolStyle copyWith({
    String? negativePrefix,
    String? negativeSuffix,
    String? prefix,
    String? suffix,
    String? fallback,
    List<(int?, int?)>? ranges,
    int? padWidth,
    String? padSymbol,
    FlowCounterSymbols? prefixValue,
    FlowCounterSymbols? suffixValue,
    FlowCounterSymbols? negativePrefixValue,
    FlowCounterSymbols? negativeSuffixValue,
    FlowCounterSymbols? padValue,
  }) => FlowCounterSymbolStyle(
    system: system,
    symbolValues: symbolValues,
    additiveSymbolValues: additiveSymbolValues,
    prefixValue: prefixValue ?? (prefix == null ? this.prefixValue : null),
    suffixValue: suffixValue ?? (suffix == null ? this.suffixValue : null),
    negativePrefixValue:
        negativePrefixValue ??
        (negativePrefix == null ? this.negativePrefixValue : null),
    negativeSuffixValue:
        negativeSuffixValue ??
        (negativeSuffix == null ? this.negativeSuffixValue : null),
    padValue: padValue ?? (padSymbol == null ? this.padValue : null),
    firstSymbol: firstSymbol,
    negativePrefix: negativePrefix ?? this.negativePrefix,
    negativeSuffix: negativeSuffix ?? this.negativeSuffix,
    prefix: prefix ?? this.prefix,
    suffix: suffix ?? this.suffix,
    fallback: fallback ?? this.fallback,
    ranges: ranges ?? this.ranges,
    padWidth: padWidth ?? this.padWidth,
    padSymbol: padSymbol ?? this.padSymbol,
    algorithm: algorithm,
    automaticRanges: automaticRanges,
  );
}
