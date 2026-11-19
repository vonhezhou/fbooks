import 'dart:math' as math;

import 'package:fbooks/application/reader/flow_margin_collapse.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// 原生块盒只接收已折叠的边界。背景不参与流高度、命中或正文语义。
class FlowMarginLayout extends MultiChildRenderObjectWidget {
  FlowMarginLayout({
    super.key,
    required List<FlowMarginLayoutItem> children,
    this.padding = EdgeInsets.zero,
    this.decoration,
    this.includePaintOverflow = false,
    Widget? background,
  }) : super(
         children: [
           if (background != null)
             FlowMarginLayoutItem._background(
               child: IgnorePointer(child: ExcludeSemantics(child: background)),
             ),
           ...children,
         ],
       );

  final EdgeInsets padding;
  final BoxDecoration? decoration;

  /// 仅文档根盒将后代视觉底边纳入滚动范围；嵌套盒仍使用逻辑流高度。
  final bool includePaintOverflow;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlowMarginLayout(
        padding,
        decoration,
        Directionality.of(context),
        includePaintOverflow,
      );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderFlowMarginLayout).update(
      padding,
      decoration,
      Directionality.of(context),
      includePaintOverflow,
    );
  }
}

class FlowMarginLayoutItem extends ParentDataWidget<_FlowMarginParentData> {
  const FlowMarginLayoutItem({
    super.key,
    required super.child,
    required this.plan,
    this.left = 0,
    this.right = 0,
  }) : assert(plan != null),
       background = false;
  const FlowMarginLayoutItem._background({required super.child})
    : plan = null,
      left = 0,
      right = 0,
      background = true;

  final FlowMarginPlan<Object?>? plan;
  final double left;
  final double right;
  final bool background;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _FlowMarginParentData;
    if (data.plan == plan &&
        data.left == left &&
        data.right == right &&
        data.background == background) {
      return;
    }
    data.plan = plan;
    data.left = left;
    data.right = right;
    data.background = background;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => FlowMarginLayout;
}

class _FlowMarginParentData extends ContainerBoxParentData<RenderBox> {
  FlowMarginPlan<Object?>? plan;
  double left = 0;
  double right = 0;
  bool background = false;
}

class _RenderFlowMarginLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FlowMarginParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FlowMarginParentData> {
  _RenderFlowMarginLayout(
    this._padding,
    this._decoration,
    this._direction,
    this._includePaintOverflow,
  );
  EdgeInsets _padding;
  BoxDecoration? _decoration;
  TextDirection _direction;
  BoxPainter? _painter;
  bool _includePaintOverflow;
  Rect _paintBounds = Rect.zero;

  void update(
    EdgeInsets padding,
    BoxDecoration? decoration,
    TextDirection direction,
    bool includePaintOverflow,
  ) {
    if (_padding == padding &&
        _decoration == decoration &&
        _direction == direction &&
        _includePaintOverflow == includePaintOverflow) {
      return;
    }
    _padding = padding;
    _decoration = decoration;
    _direction = direction;
    _includePaintOverflow = includePaintOverflow;
    _painter?.dispose();
    _painter = null;
    markNeedsLayout();
  }

  EdgeInsets get _border =>
      _decoration?.border?.dimensions.resolve(_direction) ?? EdgeInsets.zero;
  EdgeInsets get _insets => _padding + _border;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FlowMarginParentData) {
      child.parentData = _FlowMarginParentData();
    }
  }

  List<RenderBox> get _flowChildren {
    final result = <RenderBox>[];
    for (var child = firstChild; child != null;) {
      final data = child.parentData! as _FlowMarginParentData;
      if (!data.background) result.add(child);
      child = data.nextSibling;
    }
    return result;
  }

  BoxConstraints _childConstraints(double width, _FlowMarginParentData data) =>
      BoxConstraints.tightFor(
        width: math.max(0, width - _insets.horizontal - data.left - data.right),
      );

  Size _flowSize(
    BoxConstraints constraints,
    FlowMarginSequenceGeometry geometry,
    List<Rect> childBounds,
  ) {
    var height = _insets.vertical + geometry.height;
    if (_includePaintOverflow) {
      for (var i = 0; i < childBounds.length; i++) {
        height = math.max(
          height,
          _insets.top + geometry.offsets[i] + childBounds[i].bottom,
        );
      }
    }
    return constraints.constrain(Size(constraints.maxWidth, height));
  }

  ({Size size, Rect paintBounds}) _dryGeometry(BoxConstraints constraints) {
    assert(constraints.hasBoundedWidth);
    final children = _flowChildren;
    final sizes = <Size>[];
    final bounds = <Rect>[];
    for (final child in children) {
      final childConstraints = _childConstraints(
        constraints.maxWidth,
        child.parentData! as _FlowMarginParentData,
      );
      if (child is _RenderFlowMarginLayout) {
        final geometry = child._dryGeometry(childConstraints);
        sizes.add(geometry.size);
        bounds.add(geometry.paintBounds);
      } else {
        final size = child.getDryLayout(childConstraints);
        sizes.add(size);
        bounds.add(Offset.zero & size);
      }
    }
    final geometry = layoutFlowMarginSequence(
      children
          .map((child) => (child.parentData! as _FlowMarginParentData).plan!)
          .toList(),
      sizes.map((size) => size.height).toList(),
    );
    final size = _flowSize(constraints, geometry, bounds);
    var paintBounds = Offset.zero & size;
    for (var i = 0; i < children.length; i++) {
      if (!bounds[i].isEmpty) {
        final data = children[i].parentData! as _FlowMarginParentData;
        paintBounds = paintBounds.expandToInclude(
          bounds[i].shift(
            Offset(_insets.left + data.left, _insets.top + geometry.offsets[i]),
          ),
        );
      }
    }
    return (size: size, paintBounds: paintBounds);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _dryGeometry(constraints).size;

  @override
  void performLayout() {
    assert(constraints.hasBoundedWidth);
    final children = _flowChildren;
    for (final child in children) {
      child.layout(
        _childConstraints(
          constraints.maxWidth,
          child.parentData! as _FlowMarginParentData,
        ),
        parentUsesSize: true,
      );
    }
    final geometry = layoutFlowMarginSequence(
      children
          .map((child) => (child.parentData! as _FlowMarginParentData).plan!)
          .toList(),
      children.map((child) => child.size.height).toList(),
    );
    final childBounds = children.map((child) => child.paintBounds).toList();
    size = _flowSize(constraints, geometry, childBounds);
    for (var i = 0; i < children.length; i++) {
      final data = children[i].parentData! as _FlowMarginParentData;
      data.offset = Offset(
        _insets.left + data.left,
        _insets.top + geometry.offsets[i],
      );
    }
    _paintBounds = Offset.zero & size;
    for (var i = 0; i < children.length; i++) {
      if (!childBounds[i].isEmpty) {
        final data = children[i].parentData! as _FlowMarginParentData;
        _paintBounds = _paintBounds.expandToInclude(
          childBounds[i].shift(data.offset),
        );
      }
    }
    for (var child = firstChild; child != null;) {
      final data = child.parentData! as _FlowMarginParentData;
      if (data.background) {
        final border = _border;
        child.layout(
          BoxConstraints.tight(
            Size(
              math.max(0, size.width - border.horizontal),
              math.max(0, size.height - border.vertical),
            ),
          ),
          parentUsesSize: false,
        );
        data.offset = Offset(border.left, border.top);
      }
      child = data.nextSibling;
    }
  }

  @override
  Rect get paintBounds => _paintBounds;

  @override
  void paint(PaintingContext context, Offset offset) {
    _painter ??= _decoration?.createBoxPainter(markNeedsPaint);
    _painter?.paint(
      context.canvas,
      offset,
      ImageConfiguration(size: size, textDirection: _direction),
    );
    defaultPaint(context, offset);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // 负外边距的可见子内容可以溢出自身流盒，命中仍沿真实位置传递。
    if (hitTestChildren(result, position: position) ||
        (Offset.zero & size).contains(position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (var child = lastChild; child != null;) {
      final current = child;
      final data = current.parentData! as _FlowMarginParentData;
      if (!data.background &&
          result.addWithPaintOffset(
            offset: data.offset,
            position: position,
            hitTest: (result, transformed) =>
                current.hitTest(result, position: transformed),
          )) {
        return true;
      }
      child = data.previousSibling;
    }
    return false;
  }

  @override
  void dispose() {
    _painter?.dispose();
    super.dispose();
  }
}
