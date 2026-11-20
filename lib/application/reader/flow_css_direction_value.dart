import 'package:fbooks/application/reader/flow_css_identifier.dart';

/// 单个完整标识符仅解码一次，不能裁掉名字内部的转义空白。
String? parseFlowCssDirection(String value) {
  final identifier = parseFlowCssIdentifier(value);
  if (identifier == null) return null;
  final keyword = flowCssAsciiLowercase(identifier);
  return const {'ltr', 'rtl', 'initial', 'inherit', 'unset'}.contains(keyword)
      ? keyword
      : null;
}
