import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;
import 'package:fbooks/application/reader/flow_css_identifier.dart';

final _numberToken = RegExp(r'[+-]?(?:\d+(?:\.\d+)?|\.\d+)(?:[eE][+-]?\d+)?');

double? parseFlowCssNumber(String value) {
  value = _trimCssSpace(value);
  final token = _numberToken.matchAsPrefix(value);
  if (token == null || token.end != value.length) return null;
  final number = double.tryParse(value);
  return number != null && number.isFinite ? number : null;
}

bool isFlowCssSimpleLengthProperty(String property) =>
    const {
      'width',
      'height',
      'border-spacing',
      'padding',
      'margin',
    }.contains(property) ||
    property.startsWith('padding-') ||
    property.startsWith('margin-');

/// 只验证简单长度 token 边界，单位能力仍由属性适配器判定；函数、引号与转义不在此前置处理。
({bool valid, String value})? inspectFlowCssSimpleLengthValue(String raw) {
  final value = raw
      .replaceAll(RegExp(r'/\*[\s\S]*?(?:\*/|$)'), ' ')
      .replaceFirst(RegExp(r'!\s*important\s*$', caseSensitive: false), '')
      .trim();
  if (RegExp(r'''[\("'\\]''').hasMatch(value)) return null;
  var index = 0;
  var tokens = 0;
  while ((index = skipFlowCssSpace(value, index)) < value.length) {
    final number = _numberToken.matchAsPrefix(value, index);
    if (number != null) {
      index = number.end;
      if (index < value.length && value[index] == '%') {
        index++;
      } else {
        index = consumeFlowCssIdentifier(value, index)?.end ?? index;
      }
    } else {
      final identifier = consumeFlowCssIdentifier(value, index);
      if (identifier == null) return (valid: false, value: value);
      index = identifier.end;
    }
    tokens++;
  }
  return (valid: tokens > 0, value: value);
}

double flowCssFontScale(dom.Element element) => switch (element.localName) {
  'h1' => 2,
  'h2' => 1.5,
  'h3' => 1.17,
  'h4' => 1,
  'h5' => .83,
  'h6' => .67,
  _ => 1,
};

final _cssEdgeWhitespace = RegExp(r'^[ \t\r\n\f]+|[ \t\r\n\f]+$');
String _trimCssSpace(String value) => value.replaceAll(_cssEdgeWhitespace, '');

({String text, int end})? consumeFlowCssNumberToken(String source, int start) {
  if (start < 0 || start >= source.length) return null;
  final match = _numberToken.matchAsPrefix(source, start);
  return match == null ? null : (text: match[0]!, end: match.end);
}

FlowLength? flowCssLengthForUnit(
  double number,
  String unit, {
  double scale = 1,
  bool allowNegative = false,
}) {
  if (!number.isFinite || !allowNegative && number < 0) return null;
  final result = switch (flowCssAsciiLowercase(unit)) {
    'px' => FlowLength(number),
    'em' => FlowLength(number * scale, FlowLengthUnit.em),
    'rem' => FlowLength(number, FlowLengthUnit.rootEm),
    'pt' => FlowLength(number * (96 / 72)),
    'pc' => FlowLength(number * 16),
    'in' => FlowLength(number * 96),
    'cm' => FlowLength(number * (96 / 2.54)),
    'mm' => FlowLength(number * (96 / 25.4)),
    'q' => FlowLength(number * (96 / 101.6)),
    _ => null,
  };
  return result != null && result.value.isFinite ? result : null;
}

FlowLength? parseFlowCssLength(
  String value, {
  double scale = 1,
  bool allowNegative = false,
}) {
  value = _trimCssSpace(value);
  final token = consumeFlowCssNumberToken(value, 0);
  if (token == null) return null;
  final number = parseFlowCssNumber(token.text);
  if (number == null || !allowNegative && number < 0) return null;
  if (token.end == value.length) {
    return number == 0 ? const FlowLength(0) : null;
  }
  if (value[token.end] == '%' && token.end + 1 == value.length) {
    return FlowLength(number, FlowLengthUnit.percent);
  }
  final unit = consumeFlowCssIdentifier(value, token.end);
  if (unit == null || unit.end != value.length) return null;
  return flowCssLengthForUnit(
    number,
    unit.value,
    scale: scale,
    allowNegative: allowNegative,
  );
}
