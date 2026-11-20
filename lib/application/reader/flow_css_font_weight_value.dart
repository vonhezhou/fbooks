import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';

const _keywords = {
  'normal',
  'bold',
  'bolder',
  'lighter',
  'initial',
  'inherit',
  'unset',
};

/// 与原生九档字重匹配；可变字体的连续权重仍不在受控配置内。
String? parseFlowCssFontWeight(String value) {
  value = trimFlowCssWhitespace(
    value.replaceAll(RegExp(r'/\*[\s\S]*?(?:\*/|$)'), ' '),
  );
  final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
  if (_keywords.contains(keyword)) return keyword;
  final number = parseFlowCssNumber(value);
  if (number == null ||
      !number.isFinite ||
      number < 100 ||
      number > 900 ||
      number % 100 != 0) {
    return null;
  }
  return number.toInt().toString();
}
