import 'package:fbooks/application/reader/flow_counter_algorithm.dart';
import 'package:fbooks/application/reader/flow_counter_style.dart';
import 'package:fbooks/application/reader/flow_counter_symbols.dart';

/// 保留文字描述符与既有继承 API，符号／累加符号可混排文字和图像引用。
class FlowCounterSymbolStyle extends FlowCounterStyle {
  const FlowCounterSymbolStyle({
    required super.system,
    this.symbolValues = const [],
    this.additiveSymbolValues = const [],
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

  FlowCounterAlgorithm<FlowCounterSymbols> get _symbolEngine =>
      FlowCounterAlgorithm(
        system: system,
        operations: const FlowCounterSymbolOperations(),
        symbols: symbolValues,
        additiveSymbols: additiveSymbolValues,
        firstSymbol: firstSymbol,
        negativePrefix: FlowCounterSymbols.text(negativePrefix),
        negativeSuffix: FlowCounterSymbols.text(negativeSuffix),
        padSymbol: FlowCounterSymbols.text(padSymbol),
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
  }) => FlowCounterSymbolStyle(
    system: system,
    symbolValues: symbolValues,
    additiveSymbolValues: additiveSymbolValues,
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
