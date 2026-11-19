import 'dart:math' as math;

/// 相邻外边距保留两个极值，直到整条相邻链结束后才求和。
class FlowMarginStrut {
  const FlowMarginStrut.zero() : positive = 0, negative = 0;
  const FlowMarginStrut._(this.positive, this.negative);
  factory FlowMarginStrut.from(double value) {
    assert(value.isFinite);
    return FlowMarginStrut._(math.max(0, value), math.min(0, value));
  }
  final double positive;
  final double negative;
  double get extent => positive + negative;
  FlowMarginStrut merge(FlowMarginStrut other) => FlowMarginStrut._(
    math.max(positive, other.positive),
    math.min(negative, other.negative),
  );
}

/// 已解析为当前字号与父宽度的块边界；hasContent 表示叶子含行框或替换内容。
/// padding／border／格式化上下文由调用方设置首尾折叠屏障。
class FlowMarginNode<T> {
  const FlowMarginNode({
    required this.value,
    this.before = 0,
    this.after = 0,
    this.collapseStart = true,
    this.collapseEnd = true,
    this.hasContent = false,
    this.children = const [],
  }) : assert(!hasContent || children.length == 0);
  final T value;
  final double before;
  final double after;
  final bool collapseStart;
  final bool collapseEnd;
  final bool hasContent;
  final List<FlowMarginNode<T>> children;
}

class FlowMarginPlan<T> {
  const FlowMarginPlan._({
    required this.value,
    required this.before,
    required this.after,
    required this.through,
    required this.children,
    required this.borderBefore,
    required this.positionMargins,
    required this.positionAfter,
  });
  final T value;
  final FlowMarginStrut before;
  final FlowMarginStrut after;
  final bool through;
  final List<FlowMarginPlan<T>> children;

  /// 空块假设有非零底边框时的起点；与真实流间距分别保留。
  final FlowMarginStrut borderBefore;
  final FlowMarginStrut positionMargins;
  final FlowMarginStrut positionAfter;
  FlowMarginPlan<T> _withMargins({
    FlowMarginStrut? before,
    FlowMarginStrut? after,
    bool alignEmptyToParentStart = false,
  }) => FlowMarginPlan._(
    value: value,
    before: before ?? this.before,
    after: after ?? this.after,
    through: through,
    children: children,
    borderBefore: alignEmptyToParentStart
        ? const FlowMarginStrut.zero()
        : borderBefore,
    positionMargins: alignEmptyToParentStart
        ? const FlowMarginStrut.zero()
        : positionMargins,
    positionAfter: positionAfter,
  );
}

FlowMarginPlan<T> collapseFlowMargins<T>(FlowMarginNode<T> node) {
  var before = FlowMarginStrut.from(node.before);
  var after = FlowMarginStrut.from(node.after);
  final children = node.children.map(collapseFlowMargins).toList();
  final through =
      !node.hasContent &&
      node.collapseStart &&
      node.collapseEnd &&
      children.every((child) => child.through);
  const zero = FlowMarginStrut.zero();
  var borderBefore = before;
  if (through) {
    for (var i = 0; i < children.length; i++) {
      borderBefore = borderBefore
          .merge(children[i].before)
          .merge(children[i].after);
      children[i] = children[i]._withMargins(
        before: zero,
        after: zero,
        alignEmptyToParentStart: true,
      );
    }
    before = borderBefore.merge(after);
    after = zero;
  } else {
    if (node.collapseStart && !node.hasContent) {
      for (var i = 0; i < children.length; i++) {
        final child = children[i];
        before = before.merge(child.before);
        children[i] = child._withMargins(before: zero);
        if (!child.through) break;
        before = before.merge(child.after);
        children[i] = children[i]._withMargins(
          after: zero,
          alignEmptyToParentStart: true,
        );
      }
    }
    if (node.collapseEnd && !node.hasContent) {
      for (var i = children.length - 1; i >= 0; i--) {
        final child = children[i];
        after = after.merge(child.after);
        children[i] = child._withMargins(after: zero);
        if (!child.through) break;
        after = after.merge(child.before);
        children[i] = children[i]._withMargins(before: zero);
      }
    }
  }
  return FlowMarginPlan._(
    value: node.value,
    before: before,
    after: after,
    through: through,
    children: List.unmodifiable(children),
    borderBefore: borderBefore,
    positionMargins: through ? before.merge(after) : zero,
    positionAfter: after,
  );
}

class FlowMarginSequenceGeometry {
  const FlowMarginSequenceGeometry(this.offsets, this.height);
  final List<double> offsets;
  final double height;
}

/// 内容高度来自实际排版，空贯通块必须为零。视觉溢出独立于非负的流布局高度。
FlowMarginSequenceGeometry layoutFlowMarginSequence<T>(
  List<FlowMarginPlan<T>> children,
  List<double> heights,
) {
  assert(children.length == heights.length);
  assert(heights.every((height) => height.isFinite && height >= 0));
  final offsets = List<double>.filled(children.length, 0);
  var pending = const FlowMarginStrut.zero();
  var positionPending = const FlowMarginStrut.zero();
  var y = 0.0;

  for (var i = 0; i < children.length; i++) {
    final child = children[i];
    pending = pending.merge(child.before);
    if (child.through) {
      assert(heights[i] == 0);
      offsets[i] = y + positionPending.merge(child.borderBefore).extent;
      positionPending = positionPending.merge(child.positionMargins);
      pending = pending.merge(child.after);
      continue;
    }
    y += pending.extent;
    offsets[i] = y;
    y += heights[i];
    pending = child.after;
    positionPending = child.positionAfter;
  }
  y += pending.extent;
  return FlowMarginSequenceGeometry(List.unmodifiable(offsets), math.max(0, y));
}
