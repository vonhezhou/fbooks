import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/features/reader/presentation/flow_border_pattern.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

Border flowPatternBorder(Border border, FlowBoxDecoration? decoration) {
  final styles = [
    decoration?.top.style,
    decoration?.right.style,
    decoration?.bottom.style,
    decoration?.left.style,
  ];
  if (!styles.any(
    (style) => const {
      FlowBoxBorderStyle.dashed,
      FlowBoxBorderStyle.dotted,
      FlowBoxBorderStyle.double,
      FlowBoxBorderStyle.groove,
      FlowBoxBorderStyle.ridge,
      FlowBoxBorderStyle.inset,
      FlowBoxBorderStyle.outset,
    }.contains(style),
  )) {
    return border;
  }
  return _PatternBorder(border, List.unmodifiable(styles));
}

/// 只替换矩形边的绘制；尺寸与布局仍由原生 Border 承载。
class _PatternBorder extends Border {
  _PatternBorder(Border border, this.patterns)
    : super(
        top: border.top,
        right: border.right,
        bottom: border.bottom,
        left: border.left,
      );
  final List<FlowBoxBorderStyle?> patterns;

  @override
  bool get isUniform =>
      super.isUniform && patterns.every((style) => style == patterns.first);

  @override
  Border scale(double t) => _PatternBorder(super.scale(t), patterns);

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    if (shape != BoxShape.rectangle ||
        borderRadius != null && borderRadius != BorderRadius.zero ||
        rect.width < left.width + right.width ||
        rect.height < top.width + bottom.width) {
      Border(top: top, right: right, bottom: bottom, left: left).paint(
        canvas,
        rect,
        textDirection: textDirection,
        shape: shape,
        borderRadius: borderRadius,
      );
      return;
    }
    final inner = Rect.fromLTRB(
      rect.left + left.width,
      rect.top + top.width,
      rect.right - right.width,
      rect.bottom - bottom.width,
    );
    final corners = [
      rect.topLeft,
      rect.topRight,
      rect.bottomRight,
      rect.bottomLeft,
    ];
    final inside = [
      inner.topLeft,
      inner.topRight,
      inner.bottomRight,
      inner.bottomLeft,
    ];
    final bands = [
      Rect.fromLTRB(rect.left, rect.top, rect.right, inner.top),
      Rect.fromLTRB(inner.right, rect.top, rect.right, rect.bottom),
      Rect.fromLTRB(rect.left, inner.bottom, rect.right, rect.bottom),
      Rect.fromLTRB(rect.left, rect.top, inner.left, rect.bottom),
    ];
    final sides = [top, right, bottom, left];
    final budget = FlowBorderPatternBudget();
    final clip = canvas.getLocalClipBounds();
    for (var index = 0; index < 4; index++) {
      final side = sides[index];
      final band = bands[index];
      final visible = band.intersect(clip);
      if (side.style == BorderStyle.none ||
          side.width == 0 ||
          visible.isEmpty) {
        continue;
      }
      final next = (index + 1) % 4;
      final path = Path()
        ..moveTo(corners[index].dx, corners[index].dy)
        ..lineTo(corners[next].dx, corners[next].dy)
        ..lineTo(inside[next].dx, inside[next].dy)
        ..lineTo(inside[index].dx, inside[index].dy)
        ..close();
      canvas.save();
      canvas.clipPath(path, doAntiAlias: false);
      paintFlowBorderPattern(
        canvas,
        band,
        visible: visible,
        horizontal: index.isEven,
        style: patterns[index] ?? FlowBoxBorderStyle.solid,
        paint: Paint()..color = side.color,
        budget: budget,
        leadingSide: index == 0 || index == 3,
      );
      canvas.restore();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is _PatternBorder &&
      super == other &&
      listEquals(patterns, other.patterns);

  @override
  int get hashCode => Object.hash(super.hashCode, Object.hashAll(patterns));
}
