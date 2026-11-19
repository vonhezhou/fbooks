import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_font_shorthand.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:html/dom.dart' as dom;

/// 原生 normal／italic face；CSS oblique 沿用原生斜体近似。
Map<dom.Element, FlowFontStyle> resolveFlowCssFontStyles(
  dom.Document document,
) {
  final styles = resolveFlowCss(
    document,
    properties: const {'font-style'},
    expandDeclaration: (property, value) {
      if (property == 'font') return expandFlowCssFontShorthand(value);
      if (property != 'font-style') return const {};
      final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
      return const {
            'normal',
            'italic',
            'oblique',
            'initial',
            'inherit',
            'unset',
          }.contains(keyword)
          ? {property: keyword!}
          : const {};
    },
    userAgentDeclarations: (element) =>
        const {
          'i',
          'em',
          'cite',
          'dfn',
          'var',
          'address',
        }.contains(element.localName)
        ? const {'font-style': 'italic'}
        : const {},
  );
  final computed = <dom.Element, FlowFontStyle>{};
  FlowFontStyle compute(dom.Element element) =>
      computed.putIfAbsent(element, () {
        return switch (styles[element]?['font-style']) {
          'normal' || 'initial' => FlowFontStyle.normal,
          'italic' || 'oblique' => FlowFontStyle.italic,
          _ =>
            element.parent == null
                ? FlowFontStyle.normal
                : compute(element.parent!),
        };
      });
  return {
    for (final element in document.querySelectorAll('*'))
      element: compute(element),
  };
}
