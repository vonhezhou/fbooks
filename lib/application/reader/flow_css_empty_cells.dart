import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:html/dom.dart' as dom;

/// 计算属性是否为 hide；可见内容判断由 HTML 适配器负责。
Map<dom.Element, bool> resolveFlowCssEmptyCells(dom.Document document) {
  final styles = resolveFlowCss(
    document,
    properties: const {'empty-cells'},
    expandDeclaration: (property, value) {
      if (property != 'empty-cells') return const {};
      final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
      return const {
            'show',
            'hide',
            'initial',
            'inherit',
            'unset',
          }.contains(keyword)
          ? {property: keyword!}
          : const {};
    },
  );
  final computed = <dom.Element, bool>{};
  bool compute(dom.Element element) => computed.putIfAbsent(
    element,
    () => switch (styles[element]?['empty-cells']) {
      'hide' => true,
      'show' || 'initial' => false,
      _ => element.parent == null ? false : compute(element.parent!),
    },
  );
  return {
    for (final element in document.querySelectorAll('*'))
      element: compute(element),
  };
}
