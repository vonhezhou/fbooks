/// 受控盒长度；相对长度在排版时根据阅读字号和父级宽度解析。
enum FlowLengthUnit { pixels, em, rootEm, percent }

class FlowLength {
  const FlowLength(this.value, [this.unit = FlowLengthUnit.pixels]);
  final double value;
  final FlowLengthUnit unit;

  double resolve({
    required double fontSize,
    required double rootFontSize,
    required double containingWidth,
  }) => switch (unit) {
    FlowLengthUnit.pixels => value,
    FlowLengthUnit.em => value * fontSize,
    FlowLengthUnit.rootEm => value * rootFontSize,
    FlowLengthUnit.percent => value * containingWidth / 100,
  };
}

/// CSS 物理边；垂直百分比也以包含块宽度为基准。
class FlowBoxInsets {
  const FlowBoxInsets({
    this.top = const FlowLength(0),
    this.right = const FlowLength(0),
    this.bottom = const FlowLength(0),
    this.left = const FlowLength(0),
  });
  final FlowLength top;
  final FlowLength right;
  final FlowLength bottom;
  final FlowLength left;
}

/// 根阅读方向可在章节加载后改变；两组受控物理边不依赖 CSS 或 Flutter。
class FlowDirectionalBoxInsets {
  const FlowDirectionalBoxInsets({
    required this.leftToRight,
    required this.rightToLeft,
  });
  final FlowBoxInsets leftToRight;
  final FlowBoxInsets rightToLeft;
  FlowBoxInsets resolve(bool rootRightToLeft) =>
      rootRightToLeft ? rightToLeft : leftToRight;
}
