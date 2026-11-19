import 'dart:math' as math;

import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:flutter/painting.dart';

class FlowBorderPatternBudget {
  int remaining = 8192;
}

/// 调用方负责隔离层或互不重叠的侧面裁剪；replace 清除获胜边的图案空隙。
void paintFlowBorderPattern(
  Canvas canvas,
  Rect rect, {
  required Rect visible,
  required bool horizontal,
  required FlowBoxBorderStyle style,
  required Paint paint,
  required FlowBorderPatternBudget budget,
  bool replace = false,
  bool leadingSide = true,
  bool collapsed = false,
}) {
  paint.isAntiAlias = false;
  final thickness = horizontal ? rect.height : rect.width;
  Rect band(double from, double to) => horizontal
      ? Rect.fromLTRB(rect.left, from, rect.right, to)
      : Rect.fromLTRB(from, rect.top, to, rect.bottom);
  final shading = collapsed
      ? switch (style) {
          FlowBoxBorderStyle.inset => FlowBoxBorderStyle.ridge,
          FlowBoxBorderStyle.outset => FlowBoxBorderStyle.groove,
          _ => style,
        }
      : style;
  if (const {
    FlowBoxBorderStyle.groove,
    FlowBoxBorderStyle.ridge,
    FlowBoxBorderStyle.inset,
    FlowBoxBorderStyle.outset,
  }.contains(shading)) {
    final base = paint.color;
    final dark = Color.lerp(
      base,
      const Color(0xff000000).withValues(alpha: base.a),
      .35,
    )!;
    final light = Color.lerp(
      base,
      const Color(0xffffffff).withValues(alpha: base.a),
      .35,
    )!;
    if (shading == FlowBoxBorderStyle.inset ||
        shading == FlowBoxBorderStyle.outset) {
      paint.color = leadingSide == (shading == FlowBoxBorderStyle.inset)
          ? dark
          : light;
      canvas.drawRect(rect, paint);
    } else {
      if (replace) canvas.drawRect(rect, Paint()..blendMode = BlendMode.clear);
      final start = horizontal ? rect.top : rect.left;
      final middle = start + thickness / 2;
      final groove = shading == FlowBoxBorderStyle.groove;
      canvas.drawRect(
        band(start, middle),
        paint..color = groove ? dark : light,
      );
      canvas.drawRect(
        band(middle, start + thickness),
        paint..color = groove ? light : dark,
      );
    }
    return;
  }
  if (style == FlowBoxBorderStyle.double) {
    // 图案空隙也属于获胜边，必须先清掉较弱相交边，不能让其从缝中透出。
    if (replace) canvas.drawRect(rect, Paint()..blendMode = BlendMode.clear);
    final start = horizontal ? rect.top : rect.left;
    canvas.drawRect(band(start, start + thickness / 3), paint);
    canvas.drawRect(band(start + thickness * 2 / 3, start + thickness), paint);
    return;
  }
  final dotted = style == FlowBoxBorderStyle.dotted;
  if (!dotted && style != FlowBoxBorderStyle.dashed || thickness < .5) {
    canvas.drawRect(rect, paint);
    return;
  }
  final length = horizontal ? rect.width : rect.height;
  final extent = math.min(length, thickness * (dotted ? 1 : 3));
  final countValue = (length + thickness) / (extent + thickness);
  if (!countValue.isFinite) {
    canvas.drawRect(rect, paint);
    return;
  }
  final count = math.max(1, countValue.floor());
  final start = horizontal ? rect.left : rect.top;
  final origin = start + (count == 1 ? (length - extent) / 2 : 0);
  final step = count == 1 ? 0.0 : (length - extent) / (count - 1);
  final first = step == 0
      ? 0
      : math.max(
          0,
          (((horizontal ? visible.left : visible.top) - origin - extent) / step)
              .ceil(),
        );
  final last = step == 0
      ? 0
      : math.min(
          count - 1,
          (((horizontal ? visible.right : visible.bottom) - origin) / step)
              .floor(),
        );
  if (last - first + 1 > budget.remaining) {
    canvas.drawRect(rect, paint);
    return;
  }
  budget.remaining -= math.max(0, last - first + 1);
  if (replace) canvas.drawRect(rect, Paint()..blendMode = BlendMode.clear);
  paint.isAntiAlias = dotted;
  for (var index = first; index <= last; index++) {
    final from = origin + index * step;
    final mark = horizontal
        ? Rect.fromLTWH(from, rect.top, extent, thickness)
        : Rect.fromLTWH(rect.left, from, thickness, extent);
    if (dotted) {
      // 短于线宽的边段缩小圆点，避免变成椭圆。
      canvas.drawCircle(mark.center, extent / 2, paint);
    } else {
      canvas.drawRect(mark, paint);
    }
  }
}
