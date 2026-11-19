import 'package:fbooks/domain/reading/flow_box_insets.dart';

/// 外边距允许负数；null 的水平边表示 auto，垂直 auto 使用零。
class FlowBoxMargin {
  const FlowBoxMargin({
    this.top = const FlowLength(0),
    this.right = const FlowLength(0),
    this.bottom = const FlowLength(0),
    this.left = const FlowLength(0),
  });
  final FlowLength top;
  final FlowLength? right;
  final FlowLength bottom;
  final FlowLength? left;
}

class FlowDirectionalBoxMargin {
  const FlowDirectionalBoxMargin({
    required this.leftToRight,
    required this.rightToLeft,
  });
  final FlowBoxMargin leftToRight;
  final FlowBoxMargin rightToLeft;
  FlowBoxMargin resolve(bool rootRightToLeft) =>
      rootRightToLeft ? rightToLeft : leftToRight;
}
