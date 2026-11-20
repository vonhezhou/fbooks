import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 标题的最小内容宽度可撑宽网格，最大内容宽度不阻止标题在网格宽度内换行。
class FlowTableCaptionLayout extends MultiChildRenderObjectWidget {
  FlowTableCaptionLayout({
    super.key,
    required this.availableWidth,
    required List<Widget> captions,
    required Widget table,
  }) : assert(availableWidth >= 0 && availableWidth < double.infinity),
       assert(captions.isNotEmpty),
       super(children: [...captions, table]);
  final double availableWidth;
  @override
  RenderFlowTableCaptionLayout createRenderObject(BuildContext context) =>
      RenderFlowTableCaptionLayout(availableWidth);
  @override
  void updateRenderObject(
    BuildContext context,
    RenderFlowTableCaptionLayout renderObject,
  ) => renderObject.availableWidth = availableWidth;
}

class _CaptionParentData extends ContainerBoxParentData<RenderBox> {}

class RenderFlowTableCaptionLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CaptionParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CaptionParentData> {
  RenderFlowTableCaptionLayout(this._availableWidth);
  double _availableWidth;
  set availableWidth(double value) {
    if (value == _availableWidth) return;
    _availableWidth = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CaptionParentData) {
      child.parentData = _CaptionParentData();
    }
  }

  List<RenderBox> get _children => [
    for (
      RenderBox? child = firstChild;
      child != null;
      child = childAfter(child)
    )
      child,
  ];

  double _minimum(List<RenderBox> children) => children.fold<double>(
    0,
    (value, child) =>
        math.max(value, child.getMinIntrinsicWidth(double.infinity)),
  );

  double _width(List<RenderBox> children) => math.max(
    _minimum(children),
    math.min(
      _availableWidth,
      children.last.getMaxIntrinsicWidth(double.infinity),
    ),
  );

  Size _measure(BoxConstraints constraints, {required bool dry}) {
    final children = _children;
    if (children.isEmpty) return constraints.smallest;
    final width = constraints.constrainWidth(_width(children));
    final childConstraints = BoxConstraints.tightFor(width: width);
    var height = 0.0;
    for (final child in children) {
      if (dry) {
        height += child.getDryLayout(childConstraints).height;
      } else {
        child.layout(childConstraints, parentUsesSize: true);
        (child.parentData! as _CaptionParentData).offset = Offset(0, height);
        height += child.size.height;
      }
    }
    return constraints.constrain(Size(width, height));
  }

  @override
  double computeMinIntrinsicWidth(double height) => _minimum(_children);
  @override
  double computeMaxIntrinsicWidth(double height) {
    final children = _children;
    return children.isEmpty
        ? 0
        : math.max(
            _minimum(children),
            children.last.getMaxIntrinsicWidth(height),
          );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _measure(constraints, dry: true);
  @override
  void performLayout() => size = _measure(constraints, dry: false);
  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
