import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:html/dom.dart' as dom;

Map<dom.Element, bool> resolveFlowCssTableBorderModels(dom.Document document) {
  final styles = resolveFlowCss(
    document,
    properties: const {'border-collapse'},
    userAgentDeclarations: (element) => element.localName == 'table'
        ? const {'border-collapse': 'separate'}
        : const {},
    expandDeclaration: (property, value) {
      if (property != 'border-collapse') return const {};
      final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
      return const {
            'separate',
            'collapse',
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
    () => switch (styles[element]?['border-collapse']) {
      'collapse' => true,
      'separate' || 'initial' => false,
      _ => element.parent == null ? false : compute(element.parent!),
    },
  );
  return {
    for (final element in document.querySelectorAll('*'))
      element: compute(element),
  };
}
