import 'package:fbooks/application/reader/flow_css_attribute_value.dart';

export 'package:fbooks/application/reader/flow_css_identifier.dart'
    show flowCssAsciiLowercase;

enum FlowCssAttributeCase { insensitive, sensitive }

class FlowCssAttributeCaseToken {
  const FlowCssAttributeCaseToken(this.mode, this.flagOffset, this.end);
  final FlowCssAttributeCase mode;
  final int flagOffset;
  final int end;
}

/// 完整非命名空间属性中的 i／s；标识符与注释边界共用字段解析。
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
