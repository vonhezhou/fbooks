import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';

/// 空前缀或通配前缀不依赖声明环境；null 名字代表真实通配类型。
({int end, String namespace, String? name})? consumeFlowCssNamespaceType(
  String source,
  int start,
) {
  final namespace = source.startsWith('*|', start)
      ? '*'
      : source.startsWith('|', start)
      ? ''
      : null;
  if (namespace == null) {
    return null;
  }
  final nameStart = start + namespace.length + 1;
  if (source.startsWith('*', nameStart)) {
    return (end: nameStart + 1, namespace: namespace, name: null);
  }
  final token = consumeFlowCssIdentifier(source, nameStart);
  return token == null
      ? null
      : (end: token.end, namespace: namespace, name: token.value);
}

({String source, String namespace, String? name})? flowCssNamespaceSelector(
  css.Selector selector,
  css.NamespaceSelector atom,
) {
  final source = flowCssSelectorSource(selector);
  final span = selector.span, part = atom.span;
  if (source == null || span == null || part == null) {
    return null;
  }
  final start = part.start.offset - span.start.offset;
  final end = part.end.offset - span.start.offset;
  if (start < 0 || end <= start || end > source.length) {
    return null;
  }
  final text = source.substring(start, end);
  final token = consumeFlowCssNamespaceType(text, 0);
  if (token == null ||
      token.end != text.length ||
      token.namespace != atom.namespace) {
    return null;
  }
  return (source: text, namespace: token.namespace, name: token.name);
}
