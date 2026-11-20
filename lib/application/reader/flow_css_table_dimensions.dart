import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

final _dimensionHint = RegExp(r'^[ \t\r\n\f]*[0-9]+[ \t\r\n\f]*$');

/// 行与单元格共用非继承高度计算；百分比高度保持在受控范围之外。
Map<dom.Element, FlowLength> resolveFlowCssTableHeights(
  dom.Document document,
) => _resolveLengths(document, 'height', const {'tr', 'td', 'th'});

/// 列组提供逐列缺省值，单元格宽度为内容盒下限；具体边界由表格布局处理。
Map<dom.Element, FlowLength> resolveFlowCssTableWidths(
  dom.Document document,
) => _resolveLengths(document, 'width', const {'col', 'colgroup', 'td', 'th'});

Map<dom.Element, FlowLength> _resolveLengths(
  dom.Document document,
  String property,
  Set<String> tags,
) {
  final styles = resolveFlowCss(
    document,
    properties: {property},
    presentationalHints: (element) {
      final raw = element.attributes[property];
      if (!tags.contains(element.localName) ||
          raw == null ||
          !_dimensionHint.hasMatch(raw)) {
        return const {};
      }
      final value = int.tryParse(raw.trim());
      return value == null ? const {} : {property: '${value}px'};
    },
    expandDeclaration: (name, value) {
      if (name != property) return const {};
      final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
      if (const {'auto', 'initial', 'inherit', 'unset'}.contains(keyword)) {
        return {property: keyword!};
      }
      final length = parseFlowCssLength(value);
      return length == null || length.unit == FlowLengthUnit.percent
          ? const {}
          : {property: value};
    },
  );
  final computed = <dom.Element, FlowLength?>{};
  FlowLength? compute(dom.Element element) => computed.putIfAbsent(element, () {
    final value = styles[element]?[property];
    if (value == 'inherit') {
      return element.parent == null ? null : compute(element.parent!);
    }
    if (value == null || const {'auto', 'initial', 'unset'}.contains(value)) {
      return null;
    }
    return parseFlowCssLength(value, scale: flowCssFontScale(element));
  });
  return {
    for (final element in document.querySelectorAll(tags.join(', ')))
      element: ?compute(element),
  };
}
