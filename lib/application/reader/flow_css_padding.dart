import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

const _edges = ['top', 'right', 'bottom', 'left'];

/// 内边距不继承；仅支持可独立解析的非负长度，保留级联与简写重置。
Map<dom.Element, FlowBoxInsets> resolveFlowCssPadding(dom.Document document) {
  final styles = resolveFlowCss(
    document,
    properties: {for (final edge in _edges) 'padding-$edge'},
    expandDeclaration: (property, value) {
      if (property != 'padding') {
        if (!property.startsWith('padding-') ||
            _length(value) != null ||
            const {
              'initial',
              'unset',
              'inherit',
            }.contains(value.toLowerCase())) {
          return {property: value};
        }
        return const {};
      }
      final values = value.trim().split(RegExp(r'\s+'));
      if (values.length == 1 &&
          const {
            'initial',
            'unset',
            'inherit',
          }.contains(values.single.toLowerCase())) {
        return {
          for (final edge in _edges)
            'padding-$edge': values.single.toLowerCase(),
        };
      }
      if (values.isEmpty ||
          values.length > 4 ||
          values.any((v) => _length(v) == null)) {
        return const {};
      }
      final expanded = switch (values.length) {
        1 => [values[0], values[0], values[0], values[0]],
        2 => [values[0], values[1], values[0], values[1]],
        3 => [values[0], values[1], values[2], values[1]],
        _ => values,
      };
      return {for (var i = 0; i < 4; i++) 'padding-${_edges[i]}': expanded[i]};
    },
  );
  final computed = <dom.Element, FlowBoxInsets>{};
  FlowBoxInsets resolve(dom.Element element) {
    return computed.putIfAbsent(element, () {
      // 阅读器控制纸面边距，出版物 body padding 不覆盖阅读偏好。
      if (element.localName == 'body') return const FlowBoxInsets();
      FlowLength edge(String edge) {
        final value = styles[element]?["padding-$edge"] ?? '';
        if (value.toLowerCase() == 'inherit' && element.parent != null) {
          final parent = resolve(element.parent!);
          return switch (edge) {
            'top' => parent.top,
            'right' => parent.right,
            'bottom' => parent.bottom,
            _ => parent.left,
          };
        }
        return _length(value, scale: _fontScale(element)) ??
            const FlowLength(0);
      }

      return FlowBoxInsets(
        top: edge('top'),
        right: edge('right'),
        bottom: edge('bottom'),
        left: edge('left'),
      );
    });
  }

  return {
    for (final entry in styles.entries)
      if (entry.key.localName != 'body' && entry.value.isNotEmpty)
        entry.key: resolve(entry.key),
  };
}

double _fontScale(dom.Element element) => switch (element.localName) {
  'h1' => 2,
  'h2' => 1.5,
  'h3' => 1.17,
  'h4' => 1,
  'h5' => .83,
  'h6' => .67,
  _ => 1,
};

FlowLength? _length(String value, {double scale = 1}) {
  final match = RegExp(
    r'^\+?((?:\d+(?:\.\d*)?|\.\d+))(px|em|rem|%|pt|pc|in|cm|mm)?$',
    caseSensitive: false,
  ).firstMatch(value.trim());
  if (match == null) return null;
  final number = double.tryParse(match[1]!);
  if (number == null || !number.isFinite) return null;
  final unit = match[2]?.toLowerCase();
  if (unit == null && number != 0) return null;
  final result = switch (unit) {
    'em' => FlowLength(number * scale, FlowLengthUnit.em),
    'rem' => FlowLength(number, FlowLengthUnit.rootEm),
    '%' => FlowLength(number, FlowLengthUnit.percent),
    'pt' => FlowLength(number * 96 / 72),
    'pc' => FlowLength(number * 16),
    'in' => FlowLength(number * 96),
    'cm' => FlowLength(number * 96 / 2.54),
    'mm' => FlowLength(number * 96 / 25.4),
    _ => FlowLength(number),
  };
  return result.value.isFinite ? result : null;
}
