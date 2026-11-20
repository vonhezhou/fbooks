import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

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
    r'^([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:e[+-]?\d+)?)(px|em|rem|%|pt|pc|in|cm|mm)?$',
    caseSensitive: false,
  ).firstMatch(value.trim());
  if (match == null) return null;
  final number = double.tryParse(match[1]!);
  if (number == null || !number.isFinite || !allowNegative && number < 0) {
    return null;
  }
  final unit = match[2]?.toLowerCase();
  // 依赖会丢弃指数百分号及后续规则；未补齐词法恢复前不宣称支持该形状。
  if (unit == '%' && match[1]!.toLowerCase().contains('e')) return null;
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
    _ => FlowLength(number),
  };
  return result.value.isFinite ? result : null;
}
