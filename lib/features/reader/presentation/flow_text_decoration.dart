import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 保留分页尺寸、排除正文坐标的装饰边界。
class FlowTextDecoration extends SingleChildRenderObjectWidget {
  const FlowTextDecoration({
    super.key,
    required super.child,
    this.outside = false,
    this.direction = TextDirection.ltr,
  });
  final bool outside;
  final TextDirection direction;

  @override
  RenderFlowTextDecoration createRenderObject(BuildContext context) =>
      RenderFlowTextDecoration(outside, direction);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderFlowTextDecoration renderObject,
  ) {
    renderObject.update(outside, direction);
  }
}

/// 外置标记只保留零宽有效行框；自然宽度文字沿逻辑起点向外绘制。
class RenderFlowTextDecoration extends RenderShiftedBox {
  RenderFlowTextDecoration([
    this._outside = false,
    this._direction = TextDirection.ltr,
  ]) : super(null);
  bool _outside;
  TextDirection _direction;
  Size _naturalSize = Size.zero;

  void update(bool outside, TextDirection direction) {
    if (_outside == outside && _direction == direction) return;
    _outside = outside;
    _direction = direction;
    markNeedsLayout();
  }

  BoxConstraints _childConstraints(BoxConstraints constraints) =>
      _outside ? BoxConstraints(maxHeight: constraints.maxHeight) : constraints;

  Size _size(Size childSize, BoxConstraints constraints) => constraints
      .constrain(Size(_outside ? 0 : childSize.width, childSize.height));

  @override
  Size computeDryLayout(BoxConstraints constraints) => _size(
    child?.getDryLayout(_childConstraints(constraints)) ?? Size.zero,
    constraints,
  );

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => child?.getDryBaseline(_childConstraints(constraints), baseline);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _outside ? 0 : super.computeMinIntrinsicWidth(height);
  @override
  double computeMaxIntrinsicWidth(double height) =>
      _outside ? 0 : super.computeMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _outside
      ? child?.getMinIntrinsicHeight(double.infinity) ?? 0
      : super.computeMinIntrinsicHeight(width);
  @override
  double computeMaxIntrinsicHeight(double width) => _outside
      ? child?.getMaxIntrinsicHeight(double.infinity) ?? 0
      : super.computeMaxIntrinsicHeight(width);

  @override
  void performLayout() {
    child?.layout(_childConstraints(constraints), parentUsesSize: true);
    _naturalSize = child?.size ?? Size.zero;
    size = _size(_naturalSize, constraints);
    if (child != null) {
      (child!.parentData! as BoxParentData).offset = Offset(
        _outside && _direction == TextDirection.ltr ? -_naturalSize.width : 0,
        0,
      );
    }
  }

  @override
  Rect get paintBounds => _outside
      ? Rect.fromLTWH(
          _direction == TextDirection.ltr ? -_naturalSize.width : 0,
          0,
          _naturalSize.width,
          _naturalSize.height,
        )
      : Offset.zero & size;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final offset = (child.parentData! as BoxParentData).offset;
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }
}
