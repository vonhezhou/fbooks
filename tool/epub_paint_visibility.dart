import 'package:flutter/rendering.dart';

/// 把全局绘制区域限制到真实祖先裁剪；透明／离台内容不作为可见证明。
Rect visibleEpubPaintBounds(
  RenderObject object,
  Rect globalBounds,
  RenderBox viewport,
) {
  var visible = globalBounds.intersect(
    viewport.localToGlobal(Offset.zero) & viewport.size,
  );
  RenderObject child = object;
  while (true) {
    final parent = child.parent;
    if (parent == null) break;
    if (parent is RenderOffstage && parent.offstage ||
        parent is RenderOpacity && parent.opacity == 0 ||
        parent is RenderAnimatedOpacity && parent.opacity.value == 0) {
      return Rect.zero;
    }
    final clip = parent.describeApproximatePaintClip(child);
    if (clip != null) {
      visible = visible.intersect(
        MatrixUtils.transformRect(parent.getTransformTo(null), clip),
      );
    }
    if (identical(parent, viewport)) break;
    child = parent;
  }
  return visible;
}
