import 'package:fbooks/domain/reading/flow_box_decoration.dart';

enum FlowCollapsedBorderOrigin {
  table,
  columnGroup,
  column,
  rowGroup,
  row,
  cell,
}

class FlowCollapsedBorderCandidate {
  const FlowCollapsedBorderCandidate({
    required this.side,
    required this.width,
    required this.origin,
  }) : assert(width >= 0 && width < double.infinity);
  final FlowBoxBorderSide side;

  /// 由调用方按所属元素字号解析的 CSS 像素宽度。
  final double width;
  final FlowCollapsedBorderOrigin origin;
  double get usedWidth => side.visible ? width : 0;
}

const _stylePriority = {
  FlowBoxBorderStyle.none: 0,
  FlowBoxBorderStyle.inset: 1,
  FlowBoxBorderStyle.groove: 2,
  FlowBoxBorderStyle.outset: 3,
  FlowBoxBorderStyle.ridge: 4,
  FlowBoxBorderStyle.dotted: 5,
  FlowBoxBorderStyle.dashed: 6,
  FlowBoxBorderStyle.solid: 7,
  FlowBoxBorderStyle.double: 8,
  FlowBoxBorderStyle.hidden: 9,
};

/// 正值表示左候选更强，零保留调用方的几何平局顺序。
int compareFlowCollapsedBorders(
  FlowCollapsedBorderCandidate candidate,
  FlowCollapsedBorderCandidate current,
) {
  final hidden = candidate.side.style == FlowBoxBorderStyle.hidden;
  final otherHidden = current.side.style == FlowBoxBorderStyle.hidden;
  if (hidden != otherHidden) return hidden ? 1 : -1;
  final none = candidate.side.style == FlowBoxBorderStyle.none;
  final otherNone = current.side.style == FlowBoxBorderStyle.none;
  if (none != otherNone) return none ? -1 : 1;
  final width = candidate.usedWidth.compareTo(current.usedWidth);
  if (width != 0) return width;
  final style = _stylePriority[candidate.side.style]!.compareTo(
    _stylePriority[current.side.style]!,
  );
  if (style != 0) return style;
  return candidate.origin.index.compareTo(current.origin.index);
}

/// 输入按块起侧、行内起侧排列；完全同级时保留先出现的候选，不用颜色破坏平局。
/// hidden 的结果仍保留身份但占用宽度为零；无候选返回 null。
FlowCollapsedBorderCandidate? resolveFlowCollapsedBorder(
  Iterable<FlowCollapsedBorderCandidate> candidates,
) {
  FlowCollapsedBorderCandidate? winner;
  for (final candidate in candidates) {
    if (winner == null || compareFlowCollapsedBorders(candidate, winner) > 0) {
      winner = candidate;
    }
  }
  return winner;
}
