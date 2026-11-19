import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:html/dom.dart' as dom;

FlowTableSpacing? _parse(String source, {double scale = 1}) {
  final parts = source
      .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), ' ')
      .trim()
      .split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.length > 2) return null;
  final values = [
    for (final part in parts) parseFlowCssLength(part, scale: scale),
  ];
  if (values.any(
    (value) => value == null || value.unit == FlowLengthUnit.percent,
  )) {
    return null;
  }
  return FlowTableSpacing(horizontal: values.first!, vertical: values.last!);
}

/// 分离边框模型的计算间距；初始零与 HTML UA 的 2px 默认值分开。
Map<dom.Element, FlowTableSpacing> resolveFlowCssTableSpacing(
  dom.Document document,
) {
  final styles = resolveFlowCss(
    document,
    properties: const {'border-spacing'},
    userAgentDeclarations: (element) => element.localName == 'table'
        ? const {'border-spacing': '2px'}
        : const {},
    presentationalHints: (element) {
      if (element.localName != 'table') return const {};
      final pixels = int.tryParse(
        (element.attributes['cellspacing'] ?? '').trim(),
      );
      return pixels != null && pixels >= 0
          ? {'border-spacing': '${pixels}px'}
          : const {};
    },
    expandDeclaration: (property, value) {
      if (property != 'border-spacing') return const {};
      final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
      return const {'initial', 'inherit', 'unset'}.contains(keyword)
          ? {property: keyword!}
          : _parse(value) == null
          ? const {}
          : {property: value};
    },
  );
  final computed = <dom.Element, FlowTableSpacing>{};
  FlowTableSpacing compute(dom.Element element) =>
      computed.putIfAbsent(element, () {
        final value = styles[element]?['border-spacing'];
        if (value == 'initial') return const FlowTableSpacing();
        if (value != null && value != 'inherit' && value != 'unset') {
          return _parse(value, scale: flowCssFontScale(element))!;
        }
        return element.parent == null
            ? const FlowTableSpacing()
            : compute(element.parent!);
      });
  return {
    for (final element in document.querySelectorAll('*'))
      element: compute(element),
  };
}
