import 'package:fbooks/application/reader/flow_collapsed_border_grid.dart';
import 'package:fbooks/application/reader/flow_collapsed_border_metrics.dart';
import 'package:fbooks/application/reader/flow_table_grid.dart';
import 'package:fbooks/domain/reading/flow_document.dart';

/// 网格、获胜边段及半边宽共同通过验证后，才允许切换原生呈现。
class FlowCollapsedTableLayout {
  const FlowCollapsedTableLayout({
    required this.grid,
    required this.borders,
    required this.metrics,
  });
  final FlowTableGrid grid;
  final FlowCollapsedBorderGrid borders;
  final FlowCollapsedBorderMetrics metrics;
}

FlowCollapsedTableLayout? buildFlowCollapsedTableLayout(
  FlowTable table, {
  required double fontSize,
  required bool rootRightToLeft,
}) {
  if (!table.collapsedBorders) return null;
  // 当前浏览器不为没有单元格覆盖的尾部 col 扩展合并网格。
  final grid = buildFlowTableGrid(table);
  if (grid == null) return null;
  final borders = buildFlowCollapsedBorderGrid(
    table,
    grid: grid,
    fontSize: fontSize,
    rootRightToLeft: rootRightToLeft,
  );
  if (borders == null) return null;
  final metrics = buildFlowCollapsedBorderMetrics(grid, borders);
  return metrics == null
      ? null
      : FlowCollapsedTableLayout(
          grid: grid,
          borders: borders,
          metrics: metrics,
        );
}
