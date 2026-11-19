import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_direction.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

const _edges = ['top', 'right', 'bottom', 'left'];
const _keywords = {'initial', 'unset', 'inherit'};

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
    bool valid(String value) =>
        allowAuto && value.toLowerCase() == 'auto' ||
        parseFlowCssLength(value, allowNegative: allowNegative) != null;
    final styles = resolveFlowCssDeclarations(
      document,
      properties: {for (final edge in _edges) '$property-$edge'},
      canonicalProperty: physical,
      userAgentDeclarations: userAgentDeclarations,
      expandDeclaration: (name, value) {
        final edges = switch (name) {
          final String name when name == property =>
            _edges.map((edge) => '$property-$edge').toList(),
          final String name when name == '$property-inline' => [
            '$property-inline-start',
            '$property-inline-end',
          ],
          final String name when name == '$property-block' => [
            '$property-block-start',
            '$property-block-end',
          ],
          _ => const <String>[],
        };
        if (edges.isEmpty) {
          return !name.startsWith('$property-') ||
                  valid(value) ||
                  _keywords.contains(value.toLowerCase())
              ? {name: value}
              : const {};
        }
        final values = value.trim().split(RegExp(r'\s+'));
        if (values.length == 1 &&
            _keywords.contains(values.single.toLowerCase())) {
          return {for (final edge in edges) edge: values.single.toLowerCase()};
        }
        if (values.length > edges.length ||
            values.any((value) => !valid(value))) {
          return const {};
        }
        final expanded = edges.length == 2
            ? [values[0], values.last]
            : switch (values.length) {
                1 => [values[0], values[0], values[0], values[0]],
                2 => [values[0], values[1], values[0], values[1]],
                3 => [values[0], values[1], values[2], values[1]],
                _ => values,
              };
        return {for (var i = 0; i < edges.length; i++) edges[i]: expanded[i]};
      },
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
