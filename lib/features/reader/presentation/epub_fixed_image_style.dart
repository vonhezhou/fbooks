import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:html/dom.dart' as dom;

/// 作者显式保留的空白页。不能把缺图、背景图或隐藏的正文当成空页。
bool fixedBlankStyleFits(dom.Document document, double width, double height) {
  final body = document.body!;
  final page = body.children.single;
  if (body.attributes.isNotEmpty ||
      page.classes.singleOrNull != 'page' ||
      page.attributes.length != 1 ||
      page.nodes.isNotEmpty ||
      document.documentElement!.attributes.keys.any(
        (key) => !const {
          'xmlns',
          'xmlns:epub',
          'lang',
          'xml:lang',
        }.contains(key.toString()),
      ) ||
      document.head!.children.any(
        (node) => !const {'meta', 'title', 'style'}.contains(node.localName),
      )) {
    return false;
  }
  final requiredStyle = {
    'margin': '0',
    'width': '${width.toInt()}px',
    'height': '${height.toInt()}px',
  };
  return width == width.toInt() &&
      height == height.toInt() &&
      _readStyles(
        document,
        null,
        (node, key, value, _) =>
            node == body && requiredStyle.remove(key) == value,
      ) &&
      requiredStyle.isEmpty;
}

/// 只接受平面规则。所有命中的声明都必须与整页原图一致，不能依赖级联覆盖。
bool fixedImageStyleFits(
  dom.Document document,
  double width,
  double height, {
  dom.Element? svg,
}) {
  if (document
      .querySelectorAll('style')
      .every((node) => svg?.contains(node) == true)) {
    return true;
  }
  var bodyMargin = false;
  var positioned = false;
  final fullWidths = <dom.Element>{};
  final fullHeights = <dom.Element>{};
  final validSheet = _readStyles(document, svg, (node, property, value, _) {
    final zero = value == '0' || value == '0px';
    final full = svg != null && value == '100%';
    final valid = switch (property) {
      'margin' || 'padding' || 'left' || 'top' => zero,
      'width' => full || value == '${width.toInt()}px',
      'height' => full || value == '${height.toInt()}px',
      'position' =>
        value == 'absolute' &&
            (node.localName == 'img' ||
                svg != null &&
                    (node == svg ||
                        node == svg.parent ||
                        node == document.body)),
      'image-rendering' ||
      'shape-rendering' ||
      'color-rendering' ||
      'text-rendering' => node == svg && value == 'optimizeSpeed',
      'z-index' => value == '0',
      'font-family' || 'letter-spacing' => node == document.body,
      _ => false,
    };
    if (!valid) return false;
    if (node == document.body && property == 'margin') bodyMargin = true;
    if (property == 'position' && (svg == null || node == svg)) {
      positioned = true;
    }
    if (svg != null && property == 'width') fullWidths.add(node);
    if (svg != null && property == 'height') fullHeights.add(node);
    return true;
  });
  if (!validSheet) return false;
  if (svg != null) {
    for (final box in [document.body, svg.parent, svg]) {
      if (!fullWidths.contains(box) || !fullHeights.contains(box)) return false;
    }
  }
  return bodyMargin && positioned;
}

/// 容器铺满视口。内部只支持位图和定位文字，或一个纵向排列的正文分组。
Map<dom.Element, Map<String, String>>? fixedPageTextStyles(
  dom.Document document,
  dom.Element wrapper,
  double width,
  double height, {
  required bool hasEmbeddedFonts,
}) {
  final styles = <dom.Element, Map<String, String>>{};
  final first = wrapper.children.first;
  final grouped = first.localName == 'div';
  bool onlySimpleHeadingClasses = true;
  final valid = _readStyles(document, null, (node, property, value, selector) {
    final zero = value == '0' || value == '0px';
    final paragraph = node.localName == 'p';
    final heading = node.localName == 'h1';
    final positionedText =
        node.parent == wrapper &&
        (paragraph || heading || (grouped && node == first));
    final nested = grouped && paragraph && node.parent == first;
    final bitmap = !grouped && node == first;
    final accepted = switch (property) {
      'margin' =>
        zero ||
            nested &&
                RegExp(r'^0 0 (?:[0-9]+(?:\.[0-9]+)?px|0)$').hasMatch(value),
      'text-indent' => nested && zero,
      'padding' => zero,
      'position' =>
        node == wrapper
            ? value == 'relative'
            : value == 'absolute' && (bitmap || positionedText),
      'overflow' => node == wrapper && value == 'hidden',
      'width' => positionedText || !nested && value == '${width.toInt()}px',
      'height' => !positionedText && !nested && value == '${height.toInt()}px',
      'left' || 'top' => positionedText || bitmap && zero,
      'font-family' ||
      'font-size' ||
      'line-height' ||
      'color' ||
      'text-align' => positionedText,
      _ => false,
    };
    if (!accepted) return false;
    final rules = styles[node] ??= {};
    // 封面标题常用两个同优先级的类分别声明通用行高和标题行高。
    // 只在简单类选择器间按源码顺序覆盖，其他冲突仍拒绝。
    if (heading && property == 'line-height') {
      final height = double.tryParse(value);
      onlySimpleHeadingClasses =
          onlySimpleHeadingClasses &&
          RegExp(r'^\.[a-zA-Z_][\w-]*$').hasMatch(selector) &&
          height != null &&
          height >= 1 &&
          height <= 4;
      if (onlySimpleHeadingClasses) {
        rules[property] = value;
        return true;
      }
    }
    return rules.putIfAbsent(property, () => value) == value;
  }, embeddedFonts: hasEmbeddedFonts);
  if (!valid || styles[document.body]?['margin'] == null) return null;
  for (final box in [wrapper, if (!grouped) first]) {
    final rules = styles[box];
    if (rules == null ||
        !rules.keys.toSet().containsAll({'position', 'width', 'height'})) {
      return null;
    }
  }
  if (!grouped &&
      (styles[first]!['left'] == null || styles[first]!['top'] == null)) {
    return null;
  }
  return styles;
}

/// 多栏需要级联处理段落的通用规则和具体类。先检查全部命中声明再交给正文解析器。
Map<dom.Element, Map<String, String>>? fixedColumnStyles(
  dom.Document document,
) {
  const allowed = {
    'width',
    'height',
    'left',
    'top',
    'position',
    'margin',
    'padding',
    'text-align',
    'text-indent',
    'line-height',
    'font-size',
    'font-family',
    'font-style',
    'font-weight',
    'color',
    'overflow',
    'z-index',
  };
  final valid = _readStyles(document, null, (node, key, value, selector) {
    if (const {
      'hyphens',
      '-moz-hyphens',
      '-webkit-hyphens',
      '-epub-hyphens',
    }.contains(key)) {
      return value == 'none' || value == 'none !important';
    }
    if (!allowed.contains(key) || value.contains('!')) return false;
    return switch (key) {
      'padding' => value == '0',
      'font-style' => value == 'normal',
      'font-family' => RegExp(r'^[a-zA-Z0-9 ,_-]+$').hasMatch(value),
      'overflow' => value == 'hidden' && node.querySelector('img') != null,
      'z-index' => const {'-2', '0', '2'}.contains(value),
      _ => true,
    };
  }, columns: true);
  if (!valid) return null;
  return resolveFlowCss(document, properties: allowed);
}

/// 只在无嵌套的纯图页使用。每张图必须明确铺满自己的定位框。
Map<dom.Element, Map<String, String>>? fixedLayerStyles(dom.Document document) {
  final styles = <dom.Element, Map<String, String>>{};
  var marginReset = false;
  final valid = _readStyles(document, null, (node, key, value, selector) {
    if (node == document.body && key == 'margin' && value == '0') {
      marginReset = true;
    }
    if (value == '0' &&
            const {'margin', 'padding', 'border-width'}.contains(key) ||
        key == 'text-rendering' && value == 'optimizeSpeed') {
      return true;
    }
    if (node.localName != 'div' && node.localName != 'img') return false;
    final props = styles.putIfAbsent(node, () => {});
    if (props.containsKey(key)) return false;
    props[key] = value;
    return true;
  }, layers: true);
  if (!valid || !marginReset) return null;
  for (final img in document.querySelectorAll('img')) {
    final props = styles[img];
    if (props == null ||
        props.remove('position') != 'absolute' ||
        props.remove('top') != '0px' ||
        props.remove('left') != '0px') {
      return null;
    }
    for (final key in [
      'width',
      'height',
      if (props.containsKey('min-width')) 'min-width',
    ]) {
      if (!const {'100%', '100.00%'}.contains(props.remove(key))) return null;
    }
    if (props.isNotEmpty) return null;
  }
  return styles;
}

bool _readStyles(
  dom.Document document,
  dom.Element? svg,
  bool Function(dom.Element, String, String, String) accept, {
  bool columns = false,
  bool layers = false,
  bool embeddedFonts = false,
}) {
  // 图内样式已随图形处理，页面规则只核对外层盒的位置和大小。
  final styles = document
      .querySelectorAll('style')
      .where((node) => svg == null || !svg.contains(node));
  if (styles.isEmpty) return false;
  if (styles.length != 1 ||
      styles.single.parent != document.head ||
      styles.single.attributes.isNotEmpty ||
      styles.single.text.length > (layers ? fixedLayerCssLimit : 16384)) {
    return false;
  }
  var css = styles.single.text.replaceAll(RegExp(r'/\*[^]*?\*/'), ' ').trim();
  if (svg != null || columns || embeddedFonts) {
    // 字体资源由正文会话处理，预览不重复解析或加载字体。
    css = css.replaceAll(RegExp(r'@font-face\s*\{[^{}]*\}'), ' ').trim();
  }
  // 仅接受 XHTML 默认命名空间和 EPUB 前缀，不解析命名空间选择器。
  css = css.replaceFirst(
    RegExp(r'^@charset "utf-8";\s*', caseSensitive: false),
    '',
  );
  for (final directive in const [
    '@namespace "http://www.w3.org/1999/xhtml";',
    '@namespace epub "http://www.idpf.org/2007/ops";',
  ]) {
    if (css.startsWith(directive)) {
      css = css.substring(directive.length).trimLeft();
    }
  }
  if (columns) {
    css = css.replaceAllMapped(RegExp(r'"([a-zA-Z0-9 _-]+)"'), (m) => m[1]!);
  }
  // 只有字体族可带简单引号。保留原值交给字体解析器，不能把 "0" 当成有效边距。
  final checked = embeddedFonts
      ? css.replaceAll(RegExp(r'''(["'])[a-zA-Z0-9 _-]+\1'''), 'family')
      : css;
  // 不处理转义、嵌套规则或外部引用，避免把未知语法拆成安全声明。
  if (RegExp(r'[^a-zA-Z0-9_.#,!:;(){}%* \t\r\n\f-]').hasMatch(checked) ||
      !layers && css.contains('*')) {
    return false;
  }
  final rule = RegExp(r'([a-zA-Z0-9_.#,*\s-]+)\{([^{}]*)\}\s*');
  final selector = RegExp(
    r'^(?:[a-z][a-z0-9]*|[.#][a-zA-Z_][\w-]*)(?:[.#][a-zA-Z_][\w-]*)*$',
  );
  // 出版工具按全书 ID 分组，直接查表，避免对每个无关 ID 都遍历页面。
  final byId = layers
      ? {
          for (final node in document.querySelectorAll('[id]'))
            '#${node.id}': node,
        }
      : null;
  final simpleId = RegExp(r'^#[a-zA-Z_][\w-]*$');
  var count = 0;
  var complex = 0;
  final selectorLimit = layers ? 8192 : (columns ? 512 : 128);
  for (var start = 0; start < css.length;) {
    final match = rule.matchAsPrefix(css, start);
    if (match == null) return false;
    start = match.end;
    for (final raw in match[1]!.split(',')) {
      final name = raw.trim();
      final id = byId != null && simpleId.hasMatch(name);
      if (layers && !id && ++complex > 128) return false;
      if (++count > selectorLimit || name.length > 128) return false;
      if (!id) {
        final parts = name.split(RegExp(r'\s+'));
        if (parts.length > 4 ||
            !parts.every((part) => part == '*' || selector.hasMatch(part))) {
          return false;
        }
      }
      final matches = id ? [?byId[name]] : document.querySelectorAll(name);
      for (final node in matches) {
        for (final declaration in match[2]!.split(';')) {
          if (declaration.trim().isEmpty) continue;
          final pair = declaration.split(':');
          if (pair.length != 2) return false;
          final property = pair.first.trim();
          final value = pair.last.trim();
          if (property != 'font-family' &&
              (value.contains('"') || value.contains("'"))) {
            return false;
          }
          if (!accept(node, property, value, name)) return false;
        }
      }
    }
  }
  return true;
}
