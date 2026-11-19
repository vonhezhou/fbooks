import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';

const _reserved = {
  'initial',
  'inherit',
  'unset',
  'revert',
  'revert-layer',
  'default',
};
const _generic = {'serif', 'sans-serif', 'cursive', 'fantasy', 'monospace'};
final _quoted = RegExp(
  r'''"(?:[^"\\\r\n\f]|\\(?:\r\n|[\s\S]))*"'''
  r"""|'(?:[^'\\\r\n\f]|\\(?:\r\n|[\s\S]))*'""",
);

/// CSS 字体族列表；完整值有效才返回，名字保留大小写及引号内空格／逗号。
List<String>? parseFlowCssFontFamilies(String source) {
  final families = <String>[];
  var offset = skipFlowCssSpace(source, 0);
  while (offset < source.length) {
    final quoted = _quoted.matchAsPrefix(source, offset);
    if (quoted != null) {
      final text = quoted[0]!;
      families.add(
        decodeFlowCssStringContent(text.substring(1, text.length - 1)),
      );
      offset = skipFlowCssSpace(source, quoted.end);
    } else {
      final words = <String>[];
      while (offset < source.length && source[offset] != ',') {
        final token = consumeFlowCssIdentifier(source, offset);
        if (token == null || _reserved.contains(token.value.toLowerCase())) {
          return null;
        }
        words.add(token.value);
        offset = skipFlowCssSpace(source, token.end);
      }
      if (words.isEmpty ||
          words.length > 1 &&
              words.any((word) => _generic.contains(word.toLowerCase()))) {
        return null;
      }
      final family = words.join(' ');
      families.add(
        _generic.contains(family.toLowerCase()) ? family.toLowerCase() : family,
      );
    }
    if (offset == source.length) return List.unmodifiable(families);
    if (source[offset] != ',') return null;
    offset = skipFlowCssSpace(source, offset + 1);
  }
  return null;
}
