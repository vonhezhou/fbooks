import 'package:fbooks/application/reader/flow_css_color.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';

const _edges = ['top', 'right', 'bottom', 'left'];
const _logicalEdges = [
  'inline-start',
  'inline-end',
  'block-start',
  'block-end',
];
const _parts = ['width', 'style', 'color'];
const _keywords = {'inherit', 'initial', 'unset'};
const _borderStyles = {
  'none',
  'hidden',
  'solid',
  'dashed',
  'dotted',
  'double',
  'groove',
  'ridge',
  'inset',
  'outset',
};

FlowLength? parseFlowCssBorderWidth(String value, {double scale = 1}) {
  final result = switch (value.toLowerCase()) {
    'thin' => const FlowLength(1),
    'medium' => const FlowLength(3),
    'thick' => const FlowLength(5),
    _ => parseFlowCssLength(value, scale: scale),
  };
  return result?.unit == FlowLengthUnit.percent ? null : result;
}

bool _valid(String part, String value) =>
    _keywords.contains(value.toLowerCase()) ||
    switch (part) {
      'width' => parseFlowCssBorderWidth(value) != null,
      'style' => _borderStyles.contains(value.toLowerCase()),
      'color' => parseFlowCssColor(value) != null,
      _ => false,
    };

/// 与级联共用的规范化值展开；命名色已由共享 CSS 打印器转为十六进制。
Map<String, String> expandFlowCssDecorationDeclaration(
  String property,
  String value,
) {
  if (property == 'background-color') {
    return _valid('color', value) ? {property: value} : const {};
  }
  final components = splitFlowCssComponents(value);
  if (components == null || components.isEmpty) return const {};
  if (property == 'background') {
    if (components.length == 1 && _keywords.contains(value.toLowerCase())) {
      return {'background-color': value};
    }
    String? color;
    for (final token in components) {
      if (parseFlowCssColor(token) != null) {
        if (color != null) return const {};
        color = token;
      } else if (!const {
            'none',
            '/',
            'repeat',
            'repeat-x',
            'repeat-y',
            'no-repeat',
            'auto',
            'cover',
            'contain',
            'scroll',
            'fixed',
            'local',
            'left',
            'right',
            'top',
            'bottom',
            'center',
            'border-box',
            'padding-box',
            'content-box',
          }.contains(token.toLowerCase()) &&
          !token.toLowerCase().startsWith('url(') &&
          parseFlowCssLength(token) == null) {
        return const {};
      }
    }
    return {'background-color': color ?? 'transparent'};
  }
  if (!property.startsWith('border')) return {property: value};
  final suffix = property.split('-').last;
  final part = _parts.contains(suffix) ? suffix : null;
  final base = part == null
      ? property
      : property.substring(0, property.length - part.length - 1);
  final groups = {
    'border': _edges,
    'border-inline': ['inline-start', 'inline-end'],
    'border-block': ['block-start', 'block-end'],
    for (final edge in [..._edges, ..._logicalEdges]) 'border-$edge': [edge],
  };
  final edges = groups[base];
  if (edges == null) return const {};
  if (part != null) {
    if (components.length > edges.length ||
        components.any((v) => !_valid(part, v))) {
      return const {};
    }
    if (components.length > 1 &&
        components.any((v) => _keywords.contains(v.toLowerCase()))) {
      return const {};
    }
    final expanded = switch (components.length) {
      1 => List.filled(edges.length, components[0]),
      2 => [components[0], components[1], components[0], components[1]],
      3 => [components[0], components[1], components[2], components[1]],
      _ => components,
    };
    return {
      for (var i = 0; i < edges.length; i++)
        'border-${edges[i]}-$part': expanded[i],
    };
  }
  if (components.length == 1 && _keywords.contains(value.toLowerCase())) {
    return {
      for (final edge in edges)
        for (final part in _parts) 'border-$edge-$part': value,
    };
  }
  final selected = <String, String>{};
  for (final token in components) {
    final matching = _parts
        .where(
          (part) =>
              _valid(part, token) && !_keywords.contains(token.toLowerCase()),
        )
        .toList();
    if (matching.length != 1 || selected.containsKey(matching.single)) {
      return const {};
    }
    selected[matching.single] = token;
  }
  return {
    for (final edge in edges)
      for (final part in _parts)
        'border-$edge-$part':
            selected[part] ??
            switch (part) {
              'width' => 'medium',
              'style' => 'none',
              _ => 'currentcolor',
            },
  };
}
