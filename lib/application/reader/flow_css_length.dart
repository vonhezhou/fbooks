import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;
import 'package:fbooks/application/reader/flow_css_identifier.dart';

final _scientificPercentage = RegExp(
  r'([+-]?(?:\d+(?:\.\d+)?|\.\d+)[eE][+-]?\d+)%+',
);

final _numberToken = RegExp(r'[+-]?(?:\d+(?:\.\d+)?|\.\d+)(?:[eE][+-]?\d+)?');

double? parseFlowCssNumber(String value) {
  value = value.trim();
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

/// 只识别 token 起点；保留重复百分号供恢复后的声明规则拒绝，不吞掉后续样式。
({String number, int end})? consumeFlowCssScientificPercentage(
  String source,
  int start,
) {
  if (start > 0) {
    final previous = source.codeUnitAt(start - 1);
    if (previous >= 0x80 ||
        previous >= 0x30 && previous <= 0x39 ||
        previous >= 0x41 && previous <= 0x5a ||
        previous >= 0x61 && previous <= 0x7a ||
        const {0x23, 0x2b, 0x2d, 0x2e, 0x5c, 0x5f}.contains(previous)) {
      return null;
    }
  }
  final match = _scientificPercentage.matchAsPrefix(source, start);
  return match == null
      ? null
      : (number: source.substring(start, match.end - 1), end: match.end);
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

FlowLength? parseFlowCssLength(
  String value, {
  double scale = 1,
  bool allowNegative = false,
}) {
  final match = RegExp(
    r'^([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:e[+-]?\d+)?)(px|em|rem|%|pt|pc|in|cm|mm|q)?$',
    caseSensitive: false,
  ).firstMatch(value.trim());
  if (match == null) return null;
  final number = double.tryParse(match[1]!);
  if (number == null || !number.isFinite || !allowNegative && number < 0) {
    return null;
  }
  final unit = match[2]?.toLowerCase();
  if (unit == null && number != 0) return null;
  final result = switch (unit) {
    'em' => FlowLength(number * scale, FlowLengthUnit.em),
    'rem' => FlowLength(number, FlowLengthUnit.rootEm),
    '%' => FlowLength(number, FlowLengthUnit.percent),
    'pt' => FlowLength(number * 96 / 72),
    'pc' => FlowLength(number * 16),
    'in' => FlowLength(number * 96),
    'cm' => FlowLength(number * 96 / 2.54),
    'mm' => FlowLength(number * 96 / 25.4),
    'q' => FlowLength(number * (96 / 101.6)),
    _ => FlowLength(number),
  };
  return result.value.isFinite ? result : null;
}
