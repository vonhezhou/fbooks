import 'package:fbooks/application/reader/flow_css_box_edges.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

/// 内边距不继承；仅支持非负长度，级联与简写规则和外边距共用。
Map<dom.Element, FlowDirectionalBoxInsets> resolveFlowCssPadding(
  dom.Document document, {
  Map<String, String> Function(dom.Element element)? userAgentDeclarations,
}) {
  FlowBoxInsets box(Map<String, FlowLength?> values) => FlowBoxInsets(
    top: values['top']!,
    right: values['right']!,
    bottom: values['bottom']!,
    left: values['left']!,
  );
  return resolveFlowCssBoxEdges(
    document,
    property: 'padding',
    userAgentDeclarations: userAgentDeclarations,
  ).map(
    (element, edges) => MapEntry(
      element,
      FlowDirectionalBoxInsets(
        leftToRight: box(edges.leftToRight),
        rightToLeft: box(edges.rightToLeft),
      ),
    ),
  );
}
