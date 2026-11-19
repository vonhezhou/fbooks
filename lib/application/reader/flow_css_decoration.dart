import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_color.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

const _edges = ['top', 'right', 'bottom', 'left'];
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

FlowLength? _width(String value, {double scale = 1}) {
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
      'width' => _width(value) != null,
      'style' => _borderStyles.contains(value.toLowerCase()),
      'color' => parseFlowCssColor(value) != null,
      _ => false,
    };

Map<String, String> _expand(String property, String value) {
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
  if (!{
    'border',
    for (final edge in _edges) 'border-$edge',
    for (final part in _parts) 'border-$part',
    for (final edge in _edges)
      for (final part in _parts) 'border-$edge-$part',
  }.contains(property)) {
    return const {};
  }
  final fields = property.split('-');
  final side = fields.length > 1 && _edges.contains(fields[1])
      ? fields[1]
      : null;
  final part = _parts.contains(fields.last) ? fields.last : null;
  final edges = side == null ? _edges : [side];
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

/// 背景色和物理边框不继承；显式 inherit 保留父级计算值。
Map<dom.Element, FlowBoxDecoration> resolveFlowCssDecoration(
  dom.Document document,
) {
  final styles = resolveFlowCss(
    document,
    properties: {
      'background-color',
      for (final edge in _edges)
        for (final part in _parts) 'border-$edge-$part',
    },
    expandDeclaration: _expand,
  );
  final computed = <dom.Element, FlowBoxDecoration>{};
  FlowBoxDecoration resolve(dom.Element element) => computed.putIfAbsent(
    element,
    () {
      FlowBoxDecoration? parent() =>
          element.parent == null ? null : resolve(element.parent!);
      FlowBoxBorderSide side(String edge) {
        FlowBoxBorderSide inherited() {
          final box = parent();
          return switch (edge) {
                'top' => box?.top,
                'right' => box?.right,
                'bottom' => box?.bottom,
                _ => box?.left,
              } ??
              const FlowBoxBorderSide();
        }

        final values = styles[element] ?? const {};
        final width = (values['border-$edge-width'] ?? 'medium').toLowerCase();
        final style = (values['border-$edge-style'] ?? 'none').toLowerCase();
        final color = (values['border-$edge-color'] ?? 'currentcolor')
            .toLowerCase();
        final visible = style == 'inherit'
            ? inherited().visible
            : _borderStyles.contains(style) &&
                  !const {'none', 'hidden'}.contains(style);
        return FlowBoxBorderSide(
          width: width == 'inherit'
              ? (inherited().visible ? inherited().width : const FlowLength(0))
              : _width(width, scale: flowCssFontScale(element)) ??
                    const FlowLength(3),
          visible: visible,
          color: color == 'inherit'
              ? inherited().color
              : parseFlowCssColor(color) ?? const FlowBoxColor.current(),
        );
      }

      final background = styles[element]?['background-color'];
      return FlowBoxDecoration(
        backgroundColor: background == null
            ? null
            : background.toLowerCase() == 'inherit'
            ? parent()?.backgroundColor ?? const FlowBoxColor(0)
            : parseFlowCssColor(background) ?? const FlowBoxColor(0),
        top: side('top'),
        right: side('right'),
        bottom: side('bottom'),
        left: side('left'),
      );
    },
  );
  return {
    for (final entry in styles.entries)
      if (entry.value.isNotEmpty) entry.key: resolve(entry.key),
  };
}
