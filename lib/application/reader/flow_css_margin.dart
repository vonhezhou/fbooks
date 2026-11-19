import 'package:fbooks/application/reader/flow_css_box_edges.dart';
import 'package:fbooks/domain/reading/flow_box_margin.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

/// 保留长度、方向和 auto；不在解析期固化字号、宽度或折叠后的几何。
Map<dom.Element, FlowDirectionalBoxMargin> resolveFlowCssMargin(
  dom.Document document, {
  Map<String, String> Function(dom.Element element)? userAgentDeclarations,
}) {
  FlowBoxMargin box(Map<String, FlowLength?> values) => FlowBoxMargin(
    top: values['top'] ?? const FlowLength(0),
    right: values['right'],
    bottom: values['bottom'] ?? const FlowLength(0),
    left: values['left'],
  );
  return resolveFlowCssBoxEdges(
    document,
    property: 'margin',
    allowNegative: true,
    allowAuto: true,
    userAgentDeclarations: userAgentDeclarations,
  ).map(
    (element, edges) => MapEntry(
      element,
      FlowDirectionalBoxMargin(
        leftToRight: box(edges.leftToRight),
        rightToLeft: box(edges.rightToLeft),
      ),
    ),
  );
}
