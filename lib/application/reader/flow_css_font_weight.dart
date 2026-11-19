import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_font_shorthand.dart';
import 'package:fbooks/application/reader/flow_css_font_weight_value.dart';
import 'package:html/dom.dart' as dom;

Map<dom.Element, int> resolveFlowCssFontWeights(dom.Document document) {
  final styles = resolveFlowCss(
    document,
    properties: const {'font-weight'},
    expandDeclaration: (property, value) {
      if (property == 'font') return expandFlowCssFontShorthand(value);
      if (property != 'font-weight') return const {};
      final weight = parseFlowCssFontWeight(value);
      return weight == null ? const {} : {property: weight};
    },
    userAgentDeclarations: (element) => switch (element.localName) {
      'b' || 'strong' => const {'font-weight': 'bolder'},
      'th' ||
      'h1' ||
      'h2' ||
      'h3' ||
      'h4' ||
      'h5' ||
      'h6' => const {'font-weight': 'bold'},
      _ => const {},
    },
  );
  final computed = <dom.Element, int>{};
  int compute(dom.Element element) => computed.putIfAbsent(element, () {
    final parent = element.parent == null ? 400 : compute(element.parent!);
    return switch (styles[element]?['font-weight']) {
      'normal' || 'initial' => 400,
      'bold' => 700,
      'bolder' =>
        parent < 400
            ? 400
            : parent < 600
            ? 700
            : 900,
      'lighter' =>
        parent < 600
            ? 100
            : parent < 800
            ? 400
            : 700,
      'inherit' || 'unset' || null => parent,
      final value => int.parse(value),
    };
  });
  return {
    for (final element in document.querySelectorAll('*'))
      element: compute(element),
  };
}
