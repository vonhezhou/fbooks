import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_color.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_direction.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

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

/// 背景色和边框不继承；逻辑 inherit 保留父级对应逻辑边的计算值。
Map<dom.Element, FlowDirectionalBoxDecoration> resolveFlowCssDecoration(
  dom.Document document,
) {
  final directions = FlowCssDirection(document);
  final ltr = _resolve(document, directions, false);
  final rtl = _resolve(document, directions, true);
  return {
    for (final entry in ltr.entries)
      entry.key: FlowDirectionalBoxDecoration(
        leftToRight: entry.value,
        rightToLeft: rtl[entry.key]!,
      ),
  };
}

Map<dom.Element, FlowBoxDecoration> _resolve(
  dom.Document document,
  FlowCssDirection directions,
  bool rootRightToLeft,
) {
  String physical(dom.Element element, String property) => directions
      .physicalProperty(element, property, rootRightToLeft: rootRightToLeft);
  final styles = resolveFlowCssDeclarations(
    document,
    properties: {
      'background-color',
      for (final edge in _edges)
        for (final part in _parts) 'border-$edge-$part',
    },
    expandDeclaration: expandFlowCssDecorationDeclaration,
    canonicalProperty: physical,
  );
  final computed = <dom.Element, FlowBoxDecoration>{};
  FlowBoxDecoration resolve(dom.Element element) =>
      computed.putIfAbsent(element, () {
        FlowBoxDecoration? parent() =>
            element.parent == null ? null : resolve(element.parent!);
        FlowBoxBorderSide side(String edge) {
          FlowBoxBorderSide inherited(String part) {
            final box = parent();
            final property =
                styles[element]?['border-$edge-$part']?.property ??
                'border-$edge-$part';
            final parentEdge = element.parent == null
                ? edge
                : physical(element.parent!, property).split('-')[1];
            return switch (parentEdge) {
                  'top' => box?.top,
                  'right' => box?.right,
                  'bottom' => box?.bottom,
                  _ => box?.left,
                } ??
                const FlowBoxBorderSide();
          }

          final values = styles[element] ?? const {};
          final width = (values['border-$edge-width']?.value ?? 'medium')
              .toLowerCase();
          final style = (values['border-$edge-style']?.value ?? 'none')
              .toLowerCase();
          final color = (values['border-$edge-color']?.value ?? 'currentcolor')
              .toLowerCase();
          final borderStyle = style == 'inherit'
              ? inherited('style').style
              : FlowBoxBorderStyle.values
                        .where((value) => value.name == style)
                        .firstOrNull ??
                    FlowBoxBorderStyle.none;
          return FlowBoxBorderSide(
            width: width == 'inherit'
                ? (inherited('width').visible
                      ? inherited('width').width
                      : const FlowLength(0))
                : _width(width, scale: flowCssFontScale(element)) ??
                      const FlowLength(3),
            style: borderStyle,
            color: color == 'inherit'
                ? inherited('color').color
                : parseFlowCssColor(color) ?? const FlowBoxColor.current(),
          );
        }

        final background = styles[element]?['background-color']?.value;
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
      });
  return {
    for (final entry in styles.entries)
      if (entry.value.isNotEmpty) entry.key: resolve(entry.key),
  };
}
