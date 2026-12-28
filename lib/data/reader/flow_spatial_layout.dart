part of 'flow_html_content.dart';

const _spatialProperties = {
  'grid-template-columns',
  'grid-auto-flow',
  'position',
  'left',
  'right',
  'top',
  'bottom',
  'display',
  'visibility',
};

// 只在同一个定位容器内配对底图和文字。样式表中的未命中规则、独立图注和
// SVG 内部文字不参与判断。没有定位或网格声明的普通章节无需再遍历正文。
bool _requiresSpatialLayout(
  dom.Document document,
  Map<dom.Element, Map<String, String>> styles,
  Map<dom.Element, FlowCssBackground> Function() backgrounds,
) {
  final body = document.body;
  if (body == null ||
      !styles.values.any(
        (style) =>
            style['position']?.toLowerCase() == 'absolute' ||
            style.containsKey('grid-template-columns'),
      )) {
    return false;
  }
  final images = <dom.Element>{};
  final labels = <dom.Element>{};
  var paired = false;
  void visit(dom.Node node, dom.Element? container, dom.Element? label) {
    if (paired) return;
    if (node is dom.Text) {
      if (label != null && node.data.trim().isNotEmpty) labels.add(label);
      return;
    }
    if (node is! dom.Element || _ignored.contains(node.localName)) return;
    final style = styles[node];
    if (_hidden(node, style)) return;
    final scope = container ?? node.parent;
    if (node.localName == 'img' || node.localName == 'svg') {
      final src = node.attributes['src']?.trim() ?? '';
      if (scope != null &&
          (node.localName == 'svg' ||
              src.startsWith('data:image/') ||
              src.isNotEmpty && _localReference(src))) {
        images.add(scope);
      }
      return;
    }
    if (style != null && _pairedColumns(node, style, styles)) {
      paired = true;
      return;
    }
    final position = style?['position']?.toLowerCase();
    if (position == 'absolute' && scope != null) {
      bool offset(String side) =>
          parseFlowCssLength(style?[side] ?? '', allowNegative: true) != null;
      if ((offset('left') || offset('right')) &&
          (offset('top') || offset('bottom'))) {
        label = scope;
      }
    }
    if (const {'absolute', 'relative', 'fixed', 'sticky'}.contains(position)) {
      container = node;
    }
    for (final child in node.nodes) {
      visit(child, container, label);
    }
  }

  visit(body, null, null);
  if (paired) return true;
  if (labels.isEmpty) return false;
  if (labels.any(images.contains)) return true;
  return labels.any(backgrounds().containsKey);
}

bool _hidden(dom.Element node, Map<String, String>? style) =>
    node.attributes.containsKey('hidden') ||
    style?['display']?.toLowerCase() == 'none' ||
    style?['visibility']?.toLowerCase() == 'hidden';

// 只认两列中重复的术语／释义或两种语言。普通卡片网格不依赖逐行对照。
bool _pairedColumns(
  dom.Element node,
  Map<String, String> style,
  Map<dom.Element, Map<String, String>> styles,
) {
  final columns = style['grid-template-columns'];
  final display = style['display']?.toLowerCase();
  if (columns == null ||
      (display != 'grid' && display != 'inline-grid') ||
      (style['grid-auto-flow'] ?? 'row').toLowerCase() != 'row' ||
      !_twoColumns(columns.toLowerCase())) {
    return false;
  }

  bool hasText(dom.Node child) {
    if (child is dom.Text) return child.data.trim().isNotEmpty;
    return child is dom.Element &&
        !_ignored.contains(child.localName) &&
        child.localName != 'svg' &&
        !_hidden(child, styles[child]) &&
        child.nodes.any(hasText);
  }

  final roles = <String>[];
  var cells = 0;
  for (final child in node.nodes) {
    if (child is dom.Text && child.data.trim().isNotEmpty) return false;
    if (child is! dom.Element ||
        _ignored.contains(child.localName) ||
        _hidden(child, styles[child])) {
      continue;
    }
    final role = node.localName == 'dl'
        ? child.localName
        : child.attributes['lang']?.trim().toLowerCase();
    if (role == null || role.isEmpty || !hasText(child)) return false;
    if (cells < 2) {
      roles.add(role);
    } else if (roles[cells % 2] != role) {
      return false;
    }
    cells++;
  }
  if (cells < 4 || cells.isOdd || roles.first == roles.last) return false;
  return node.localName != 'dl' || roles.first == 'dt' && roles.last == 'dd';
}

final _repeatTwo = RegExp(r'^repeat\(\s*2\s*,\s*([^,()]+)\)$');

bool _twoColumns(String value) {
  bool track(String token) =>
      token == 'auto' ||
      (token.endsWith('fr') &&
          (parseFlowCssNumber(token.substring(0, token.length - 2)) ?? 0) >
              0) ||
      (parseFlowCssLength(token)?.value ?? 0) > 0;
  final repeated = _repeatTwo.firstMatch(value);
  if (repeated != null) return track(repeated[1]!.trim());
  final tracks = splitFlowCssComponents(value);
  return tracks != null && tracks.length == 2 && tracks.every(track);
}
