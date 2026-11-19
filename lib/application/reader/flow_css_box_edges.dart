import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_box_edge_value.dart';
import 'package:fbooks/application/reader/flow_css_direction.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

const _edges = ['top', 'right', 'bottom', 'left'];

/// null 表示 auto，长度仍在实际排版时解析；仅供盒属性适配器装配领域值。
class FlowCssBoxEdges {
  const FlowCssBoxEdges(this.leftToRight, this.rightToLeft);
  final Map<String, FlowLength?> leftToRight;
  final Map<String, FlowLength?> rightToLeft;
}

Map<dom.Element, FlowCssBoxEdges> resolveFlowCssBoxEdges(
  dom.Document document, {
  required String property,
  bool allowNegative = false,
  bool allowAuto = false,
  Map<String, String> Function(dom.Element element)? userAgentDeclarations,
}) {
  final directions = FlowCssDirection(document);
  Map<dom.Element, Map<String, FlowLength?>> resolve(bool rootRtl) {
    String physical(dom.Element element, String name) =>
        directions.physicalProperty(element, name, rootRightToLeft: rootRtl);
    final styles = resolveFlowCssDeclarations(
      document,
      properties: {for (final edge in _edges) '$property-$edge'},
      canonicalProperty: physical,
      userAgentDeclarations: userAgentDeclarations,
      expandDeclaration: (name, value) => expandFlowCssBoxEdgeDeclaration(
        name,
        value,
        property: property,
        allowNegative: allowNegative,
        allowAuto: allowAuto,
      ),
    );
    final computed = <dom.Element, Map<String, FlowLength?>>{};
    Map<String, FlowLength?> compute(dom.Element element) =>
        computed.putIfAbsent(element, () {
          FlowLength? edge(String edge) {
            // 与既有纸面偏好一致，出版物 body 的盒边不覆盖阅读器。
            if (element.localName == 'body') return const FlowLength(0);
            final declaration = styles[element]?['$property-$edge'];
            final value = declaration?.value ?? '';
            if (value.toLowerCase() == 'inherit' && element.parent != null) {
              final parentEdge = physical(
                element.parent!,
                declaration!.property,
              ).substring(property.length + 1);
              return compute(element.parent!)[parentEdge];
            }
            if (allowAuto && value.toLowerCase() == 'auto') return null;
            return parseFlowCssLength(
                  value,
                  scale: flowCssFontScale(element),
                  allowNegative: allowNegative,
                ) ??
                const FlowLength(0);
          }

          return Map.unmodifiable({
            for (final name in _edges) name: edge(name),
          });
        });
    return {
      for (final entry in styles.entries)
        if (entry.key.localName != 'body' && entry.value.isNotEmpty)
          entry.key: compute(entry.key),
    };
  }

  final ltr = resolve(false);
  final rtl = resolve(true);
  return {
    for (final entry in ltr.entries)
      entry.key: FlowCssBoxEdges(entry.value, rtl[entry.key]!),
  };
}
