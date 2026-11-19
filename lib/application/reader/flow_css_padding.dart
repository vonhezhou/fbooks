import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

const _edges = ['top', 'right', 'bottom', 'left'];

/// 内边距不继承；仅支持可独立解析的非负长度，保留级联与简写重置。
Map<dom.Element, FlowDirectionalBoxInsets> resolveFlowCssPadding(
  dom.Document document,
) {
  final directions = resolveFlowCss(
    document,
    properties: const {'direction'},
    expandDeclaration: (property, value) =>
        property == 'direction' &&
            !const {
              'ltr',
              'rtl',
              'inherit',
              'unset',
              'initial',
            }.contains(value.toLowerCase())
        ? const {}
        : {property: value},
  );
  final ltr = _resolve(document, directions, false);
  final rtl = _resolve(document, directions, true);
  return {
    for (final entry in ltr.entries)
      entry.key: FlowDirectionalBoxInsets(
        leftToRight: entry.value,
        rightToLeft: rtl[entry.key]!,
      ),
  };
}

Map<dom.Element, FlowBoxInsets> _resolve(
  dom.Document document,
  Map<dom.Element, Map<String, String>> directions,
  bool rootRightToLeft,
) {
  final directionCache = <dom.Element, bool>{};
  bool rightToLeft(dom.Element element) =>
      directionCache.putIfAbsent(element, () {
        final value = directions[element]?['direction']?.toLowerCase();
        if (value == 'rtl') return true;
        if (value == 'ltr' || value == 'initial') return false;
        if (value != 'inherit' && value != 'unset') {
          final attribute = element.attributes['dir']?.toLowerCase();
          if (attribute == 'rtl') return true;
          if (attribute == 'ltr') return false;
        }
        return element.parent != null
            ? rightToLeft(element.parent!)
            : rootRightToLeft;
      });
  String physical(dom.Element element, String property) => switch (property) {
    'padding-inline-start' =>
      rightToLeft(element) ? 'padding-right' : 'padding-left',
    'padding-inline-end' =>
      rightToLeft(element) ? 'padding-left' : 'padding-right',
    'padding-block-start' => 'padding-top',
    'padding-block-end' => 'padding-bottom',
    _ => property,
  };
  final styles = resolveFlowCssDeclarations(
    document,
    properties: {for (final edge in _edges) 'padding-$edge'},
    canonicalProperty: physical,
    expandDeclaration: (property, value) {
      final edges = switch (property) {
        'padding' => _edges.map((edge) => 'padding-$edge').toList(),
        'padding-inline' => ['padding-inline-start', 'padding-inline-end'],
        'padding-block' => ['padding-block-start', 'padding-block-end'],
        _ => const <String>[],
      };
      if (edges.isEmpty) {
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
        return {for (final edge in edges) edge: values.single.toLowerCase()};
      }
      if (values.isEmpty ||
          values.length > edges.length ||
          values.any((v) => _length(v) == null)) {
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
  final computed = <dom.Element, FlowBoxInsets>{};
  FlowBoxInsets resolve(dom.Element element) {
    return computed.putIfAbsent(element, () {
      // 阅读器控制纸面边距，出版物 body padding 不覆盖阅读偏好。
      if (element.localName == 'body') return const FlowBoxInsets();
      FlowLength edge(String edge) {
        final declaration = styles[element]?['padding-$edge'];
        final value = declaration?.value ?? '';
        if (value.toLowerCase() == 'inherit' && element.parent != null) {
          final parent = resolve(element.parent!);
          // 逻辑 inherit 读取父级对应逻辑边，不能读取子方向映射后的物理边。
          final parentEdge = physical(
            element.parent!,
            declaration!.property,
          ).replaceFirst('padding-', '');
          return switch (parentEdge) {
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
