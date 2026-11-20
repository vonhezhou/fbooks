import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';

/// 空前缀或通配前缀不依赖声明环境；null 名字代表真实通配类型。
({int end, String namespace, String? name})? consumeFlowCssNamespaceType(
  String source,
  int start,
) {
  if (start < 0 || start >= source.length) {
    return null;
  }
  final wildcard = source[start] == '*';
  final separator = wildcard ? _comments(source, start + 1) : start;
  if (separator == null || !source.startsWith('|', separator)) {
    return null;
  }
  final namespace = wildcard ? '*' : '';
  final nameStart = _comments(source, separator + 1);
  if (nameStart == null) {
    return null;
  }
  if (source.startsWith('*', nameStart)) {
    return (end: nameStart + 1, namespace: namespace, name: null);
  }
  final token = consumeFlowCssIdentifier(source, nameStart);
  return token == null
      ? null
      : (end: token.end, namespace: namespace, name: token.value);
}

/// token 间只跳过注释，真实空白不具有相同邻接语义。
int? _comments(String source, int index) {
  while (source.startsWith('/*', index)) {
    final end = source.indexOf('*/', index + 2);
    if (end < 0) {
      return null;
    }
    index = end + 2;
  }
  return index;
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
  if (text.length > 65536) {
    return null;
  }
  final token = consumeFlowCssNamespaceType(text, 0);
  if (token == null ||
      token.end != text.length ||
      token.namespace != atom.namespace) {
    return null;
  }
  return (source: text, namespace: token.namespace, name: token.name);
}
