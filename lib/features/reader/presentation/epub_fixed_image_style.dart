import 'package:html/dom.dart' as dom;

/// 只接受平面规则。所有命中的声明都必须与整页原图一致，不能依赖级联覆盖。
bool fixedImageStyleFits(dom.Document document, double width, double height) {
  final styles = document.querySelectorAll('style');
  if (styles.isEmpty) return true;
  if (styles.length != 1 ||
      styles.single.parent != document.head ||
      styles.single.attributes.isNotEmpty ||
      styles.single.text.length > 16384) {
    return false;
  }
  var css = styles.single.text.replaceAll(RegExp(r'/\*[^]*?\*/'), ' ').trim();
  // 仅接受 XHTML 默认命名空间和 EPUB 前缀，不解析命名空间选择器。
  for (final directive in const [
    '@charset "UTF-8";',
    '@namespace "http://www.w3.org/1999/xhtml";',
    '@namespace epub "http://www.idpf.org/2007/ops";',
  ]) {
    if (css.startsWith(directive)) {
      css = css.substring(directive.length).trimLeft();
    }
  }
  // 不处理转义、字符串、嵌套规则或外部引用，避免把未知语法拆成安全声明。
  if (RegExp(r'[^a-zA-Z0-9_.#,!:;(){}% \t\r\n\f-]').hasMatch(css)) {
    return false;
  }
  final rule = RegExp(r'([a-zA-Z0-9_.#,\s-]+)\{([^{}]*)\}\s*');
  final selector = RegExp(
    r'^(?:[a-z][a-z0-9]*|[.#][a-zA-Z_][\w-]*)(?:[.#][a-zA-Z_][\w-]*)*$',
  );
  var bodyMargin = false;
  var positioned = false;
  var count = 0;
  for (var start = 0; start < css.length;) {
    final match = rule.matchAsPrefix(css, start);
    if (match == null) return false;
    start = match.end;
    for (final raw in match[1]!.split(',')) {
      final name = raw.trim();
      final parts = name.split(RegExp(r'\s+'));
      if (++count > 128 ||
          name.length > 128 ||
          parts.length > 4 ||
          !parts.every(selector.hasMatch)) {
        return false;
      }
      for (final node in document.querySelectorAll(name)) {
        for (final declaration in match[2]!.split(';')) {
          if (declaration.trim().isEmpty) continue;
          final pair = declaration.split(':');
          if (pair.length != 2) return false;
          final property = pair.first.trim();
          final value = pair.last.trim();
          final zero = value == '0' || value == '0px';
          final valid = switch (property) {
            'margin' || 'padding' || 'left' || 'top' => zero,
            'width' => value == '${width.toInt()}px',
            'height' => value == '${height.toInt()}px',
            'position' => node.localName == 'img' && value == 'absolute',
            'z-index' => value == '0',
            'font-family' || 'letter-spacing' => node == document.body,
            _ => false,
          };
          if (!valid) return false;
          if (node == document.body && property == 'margin') bodyMargin = true;
          if (property == 'position') positioned = true;
        }
      }
    }
  }
  return bodyMargin && positioned;
}
