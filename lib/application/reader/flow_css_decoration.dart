import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_color.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_direction.dart';
import 'package:fbooks/application/reader/flow_css_decoration_value.dart';

import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:html/dom.dart' as dom;

export 'package:fbooks/application/reader/flow_css_decoration_value.dart'
    show expandFlowCssDecorationDeclaration;

const _edges = ['top', 'right', 'bottom', 'left'];
const _parts = ['width', 'style', 'color'];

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
                : parseFlowCssBorderWidth(
                        width,
                        scale: flowCssFontScale(element),
                      ) ??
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
