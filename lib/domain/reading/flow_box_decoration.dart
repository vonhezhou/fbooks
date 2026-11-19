import 'package:fbooks/domain/reading/flow_box_insets.dart';

/// ARGB 色值；空值表示当前阅读前景色，不依赖平台颜色类型。
class FlowBoxColor {
  const FlowBoxColor(this.argb);
  const FlowBoxColor.current() : argb = null;
  final int? argb;
}

enum FlowBoxBorderStyle {
  none,
  hidden,
  dotted,
  dashed,
  solid,
  double,
  groove,
  ridge,
  inset,
  outset,
}

/// 保留作者线型身份；绘制端按受控线型呈现，浮雕类使用受控明暗色阶。
class FlowBoxBorderSide {
  const FlowBoxBorderSide({
    this.width = const FlowLength(3),
    this.color = const FlowBoxColor.current(),
    bool visible = false,
    FlowBoxBorderStyle? style,
  }) : style =
           style ??
           (visible ? FlowBoxBorderStyle.solid : FlowBoxBorderStyle.none);
  final FlowLength width;
  final FlowBoxColor color;
  final FlowBoxBorderStyle style;
  bool get visible =>
      style != FlowBoxBorderStyle.none && style != FlowBoxBorderStyle.hidden;
}

class FlowBoxDecoration {
  const FlowBoxDecoration({
    this.backgroundColor,
    this.top = const FlowBoxBorderSide(),
    this.right = const FlowBoxBorderSide(),
    this.bottom = const FlowBoxBorderSide(),
    this.left = const FlowBoxBorderSide(),
  });
  final FlowBoxColor? backgroundColor;
  final FlowBoxBorderSide top;
  final FlowBoxBorderSide right;
  final FlowBoxBorderSide bottom;
  final FlowBoxBorderSide left;

  bool get hasPaint =>
      (backgroundColor != null &&
          (backgroundColor!.argb == null ||
              (backgroundColor!.argb! >>> 24) != 0)) ||
      [
        top,
        right,
        bottom,
        left,
      ].any((side) => side.visible && side.width.value > 0);
}

/// 根阅读方向变化时选择对应物理盒，显式出版物方向已由适配器处理。
class FlowDirectionalBoxDecoration {
  const FlowDirectionalBoxDecoration({
    required this.leftToRight,
    required this.rightToLeft,
  });
  final FlowBoxDecoration leftToRight;
  final FlowBoxDecoration rightToLeft;
  FlowBoxDecoration resolve(bool rootRightToLeft) =>
      rootRightToLeft ? rightToLeft : leftToRight;
  bool get hasPaint => leftToRight.hasPaint || rightToLeft.hasPaint;
}
