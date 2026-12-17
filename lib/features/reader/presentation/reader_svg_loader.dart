import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:html/parser.dart' as html;
import 'package:xml/xml.dart';

/// 只适配已清洗的阅读器 SVG。转换发生在绘制库的编译阶段，旧缓存也能直接使用。
class ReaderSvgLoader extends SvgLoader<void> {
  const ReaderSvgLoader(this.bytes, {super.theme});

  final Uint8List bytes;

  @override
  int get hashCode => Object.hash(bytes, theme);

  @override
  bool operator ==(Object other) =>
      other is ReaderSvgLoader && other.bytes == bytes && other.theme == theme;

  @override
  String provideSvg(void message) => positionSvgText(utf8.decode(bytes));
}

final _list = RegExp(r'<tspan\s[^>]*?\bx="[^"]*[,\s]');
final _separator = RegExp(r'\s*,\s*|\s+');
final _plainValue = RegExp(r'^[a-zA-Z0-9_#. -]{1,128}$');
// 只拆分单个 UTF-16 码元可表达的拉丁字母、标点和空格，不切断组合字符。
final _latin = RegExp(
  r"^[\x20-\x7e\u00a0-\u02af\u1d00-\u1d7f\u2010-\u2027\ufb00-\ufb06]+$",
);

/// flutter_svg 仅支持单个 x。保留父节点的变换和样式，逐字设置绝对横坐标。
String positionSvgText(String source) {
  if (!_list.hasMatch(source)) return source;
  final document = XmlDocument.parse(source);
  final spans = document.findAllElements('tspan').toList();
  final tree = html.parse(source);
  final nodes = tree.querySelectorAll('tspan');
  if (nodes.length != spans.length) return source;
  final styles = resolveFlowCss(
    tree,
    properties: const {
      'font-size',
      'font-family',
      'font-weight',
      'fill',
      'stroke',
    },
  );
  final originalCount = document.descendants.whereType<XmlElement>().length;
  var count = originalCount;
  for (final (index, span) in spans.indexed) {
    final x = span.getAttribute('x');
    if (x == null) continue;
    if (x.length > 128 * 1024) return source;
    final positions = x.trim().split(_separator);
    final node = nodes[index];
    if (node.attributes['x'] != x || node.text != span.innerText) return source;
    // 绘制库不解析样式表。只传递已支持的字体和纯色，避免引入资源引用。
    for (final entry
        in styles[node]?.entries ?? const <MapEntry<String, String>>[]) {
      if (_plainValue.hasMatch(entry.value)) {
        span.setAttribute(entry.key, entry.value);
      }
    }
    if (positions.length < 2) continue;
    final text = span.innerText;
    count += positions.length;
    if (count > 10000 ||
        span.ancestors.length > 128 ||
        span.parentElement?.name.local != 'text' ||
        span.children.length != 1 ||
        span.children.single is! XmlText ||
        !_latin.hasMatch(text) ||
        positions.length > text.length ||
        span.attributes.any(
          (a) =>
              const {'dx', 'dy', 'rotate', 'textLength'}.contains(a.name.local),
        ) ||
        positions.any((v) => v.length > 32 || parseFlowCssNumber(v) == null)) {
      return source;
    }
    span.removeAttribute('x');
    span.children.clear();
    for (final (i, value) in positions.indexed) {
      // SVG 允许坐标少于字符，最后一个位置后的文字继续自然排版。
      final run = i == positions.length - 1 ? text.substring(i) : text[i];
      span.children.add(
        XmlElement(
          XmlName('tspan'),
          [XmlAttribute(XmlName('x'), value)],
          [XmlText(run)],
        ),
      );
    }
  }
  if (count == originalCount) return source;
  final result = document.toXmlString();
  return utf8.encode(result).length <= 4 * 1024 * 1024 ? result : source;
}
