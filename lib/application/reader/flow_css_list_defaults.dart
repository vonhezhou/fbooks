import 'package:html/dom.dart' as dom;

const _listAncestors = {'ol', 'ul', 'dl', 'dir', 'menu'};

int flowCssListAncestorCount(dom.Element element) =>
    _ancestorCount(element, _listAncestors);

int _ancestorCount(dom.Element element, Set<String> tags) {
  var depth = 0;
  for (var parent = element.parent; parent != null; parent = parent.parent) {
    if (tags.contains(parent.localName)) depth++;
  }
  return depth;
}

/// 受控 ol／ul 采用横排 HTML 默认盒；作者声明经独立来源覆盖这些值。
Map<String, String> flowCssListBoxDefaults(dom.Element element) =>
    element.localName == 'ol' || element.localName == 'ul'
    ? {
        'margin-block': flowCssListAncestorCount(element) == 0 ? '1em' : '0',
        'padding-inline-start': '40px',
      }
    : const {};

String flowCssDefaultUnorderedListType(dom.Element element) =>
    switch (_ancestorCount(element, const {'ol', 'ul', 'dir', 'menu'})) {
      0 => 'disc',
      1 => 'circle',
      _ => 'square',
    };
