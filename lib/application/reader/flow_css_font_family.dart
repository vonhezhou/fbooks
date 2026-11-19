import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_font_family_value.dart';
import 'package:fbooks/application/reader/flow_css_font_shorthand.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:html/dom.dart' as dom;

/// 空列表表示应用默认字体；非空列表保留出版物的有序后备。
Map<dom.Element, List<String>> resolveFlowCssFontFamilies(
  dom.Document document,
) {
  final styles = resolveFlowCss(
    document,
    properties: const {'font-family'},
    expandDeclaration: (property, value) {
      if (property == 'font') return expandFlowCssFontShorthand(value);
      if (property != 'font-family') return const {};
      final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
      if (const {'initial', 'inherit', 'unset'}.contains(keyword)) {
        return {property: keyword!};
      }
      return parseFlowCssFontFamilies(value) == null
          ? const {}
          : {property: value};
    },
    userAgentDeclarations: (element) =>
        const {'code', 'pre', 'kbd', 'samp', 'tt'}.contains(element.localName)
        ? const {'font-family': 'monospace'}
        : const {},
  );
  final computed = <dom.Element, List<String>>{};
  List<String> compute(dom.Element element) =>
      computed.putIfAbsent(element, () {
        final value = styles[element]?['font-family'];
        if (value == 'initial') return const [];
        if (value != null && value != 'inherit' && value != 'unset') {
          return parseFlowCssFontFamilies(value)!;
        }
        return element.parent == null ? const [] : compute(element.parent!);
      });
  return {
    for (final element in document.querySelectorAll('*'))
      element: compute(element),
  };
}
