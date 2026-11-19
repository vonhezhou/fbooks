import 'package:fbooks/application/reader/flow_css_length.dart';

const _edges = ['top', 'right', 'bottom', 'left'];
const _keywords = {'initial', 'unset', 'inherit'};

/// 值展开与逻辑边映射分开；长度使用值仍由实际字号和父宽度解析。
Map<String, String> expandFlowCssBoxEdgeDeclaration(
  String name,
  String value, {
  required String property,
  bool allowNegative = false,
  bool allowAuto = false,
}) {
  bool valid(String value) =>
      allowAuto && value.toLowerCase() == 'auto' ||
      parseFlowCssLength(value, allowNegative: allowNegative) != null;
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
  if (values.length == 1 && _keywords.contains(values.single.toLowerCase())) {
    return {for (final edge in edges) edge: values.single.toLowerCase()};
  }
  if (values.length > edges.length || values.any((value) => !valid(value))) {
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
}
