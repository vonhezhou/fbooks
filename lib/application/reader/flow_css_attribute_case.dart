import 'package:fbooks/application/reader/flow_css_attribute_value.dart';

enum FlowCssAttributeCase { insensitive, sensitive }

class FlowCssAttributeCaseToken {
  const FlowCssAttributeCaseToken(this.mode, this.flagOffset, this.end);
  final FlowCssAttributeCase mode;
  final int flagOffset;
  final int end;
}

/// 只识别完整非命名空间属性中的 i／s，名字转义与字段内部注释仍不开放。
FlowCssAttributeCaseToken? parseFlowCssAttributeCase(String source, int start) {
  final token = parseFlowCssAttributeValue(source, start);
  if (token == null || token.flag == null) {
    return null;
  }
  return FlowCssAttributeCaseToken(
    token.flag == 'i'
        ? FlowCssAttributeCase.insensitive
        : FlowCssAttributeCase.sensitive,
    token.flagOffset!,
    token.end,
  );
}

final _asciiUpper = RegExp(r'[A-Z]');

/// Selectors 的 i 标志只折叠 ASCII A–Z，保留其他 Unicode 字符及代理对。
String flowCssAsciiLowercase(String value) => value.replaceAllMapped(
  _asciiUpper,
  (match) => String.fromCharCode(match[0]!.codeUnitAt(0) + 32),
);
