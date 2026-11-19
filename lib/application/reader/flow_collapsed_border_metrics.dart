import 'dart:math' as math;

import 'package:fbooks/application/reader/flow_collapsed_border_grid.dart';
import 'package:fbooks/application/reader/flow_table_grid.dart';

/// 共享边中心线内侧的半宽；左右保持逻辑身份，由原生表格方向映射。
class FlowTableBorderInsets {
  const FlowTableBorderInsets({
    this.top = 0,
    this.inlineEnd = 0,
    this.bottom = 0,
    this.inlineStart = 0,
  });
  final double top, inlineEnd, bottom, inlineStart;
}

class FlowCollapsedBorderMetrics {
  const FlowCollapsedBorderMetrics({
    required this.cells,
    required this.tableInsets,
  });

  /// 与源顺序网格的 cells 一一对应，不扩展跨格槽位。
  final List<FlowTableBorderInsets> cells;
  final FlowTableBorderInsets tableInsets;
}

class _InvalidMetrics implements Exception {
  const _InvalidMetrics();
}

class _Line {
  final segments = <FlowTableBorderSegment>[];

  void validate(int extent) {
    segments.sort((a, b) => a.start.compareTo(b.start));
    var end = 0;
    for (final segment in segments) {
      if (segment.start < end ||
          segment.start < 0 ||
          segment.end <= segment.start ||
          segment.end > extent ||
          !segment.winner.usedWidth.isFinite ||
          segment.winner.usedWidth < 0) {
        throw const _InvalidMetrics();
      }
      end = segment.end;
    }
  }

  double halfWidth(int start, int end, void Function() tick) {
    var low = 0;
    var high = segments.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (segments[middle].end <= start) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    var width = 0.0;
    for (
      var index = low;
      index < segments.length && segments[index].start < end;
      index++
    ) {
      tick();
      width = math.max(width, segments[index].winner.usedWidth / 2);
    }
    return width;
  }
}

/// 由已决共享边推导固有尺寸；异常结构或扫描超限时保留分离布局。
FlowCollapsedBorderMetrics? buildFlowCollapsedBorderMetrics(
  FlowTableGrid grid,
  FlowCollapsedBorderGrid borders,
) {
  if (grid.rows < 1 ||
      grid.columns < 1 ||
      grid.columns > 4096 ||
      borders.rows != grid.rows ||
      borders.columns != grid.columns ||
      borders.segments.length > 65536) {
    return null;
  }
  try {
    var work = 0;
    void tick() {
      if (++work > 1048576) throw const _InvalidMetrics();
    }

    final horizontal = <int, _Line>{};
    final vertical = <int, _Line>{};
    for (final segment in borders.segments) {
      final isHorizontal = segment.axis == FlowTableBorderAxis.horizontal;
      final limit = isHorizontal ? grid.rows : grid.columns;
      if (segment.line < 0 || segment.line > limit) {
        throw const _InvalidMetrics();
      }
      (isHorizontal ? horizontal : vertical)
          .putIfAbsent(segment.line, _Line.new)
          .segments
          .add(segment);
    }
    for (final line in horizontal.values) {
      line.validate(grid.columns);
    }
    for (final line in vertical.values) {
      line.validate(grid.rows);
    }
    double h(int row, int start, int end) =>
        horizontal[row]?.halfWidth(start, end, tick) ?? 0;
    double v(int column, int start, int end) =>
        vertical[column]?.halfWidth(start, end, tick) ?? 0;
    final cells = <FlowTableBorderInsets>[];
    for (final cell in grid.cells) {
      tick();
      final endRow = cell.row + cell.rowSpan;
      final endColumn = cell.column + cell.columnSpan;
      if (cell.row < 0 ||
          cell.column < 0 ||
          cell.rowSpan < 1 ||
          cell.columnSpan < 1 ||
          endRow > grid.rows ||
          endColumn > grid.columns) {
        throw const _InvalidMetrics();
      }
      cells.add(
        FlowTableBorderInsets(
          top: h(cell.row, cell.column, endColumn),
          inlineEnd: v(endColumn, cell.row, endRow),
          bottom: h(endRow, cell.column, endColumn),
          inlineStart: v(cell.column, cell.row, endRow),
        ),
      );
    }
    final top = h(0, 0, grid.columns);
    final bottom = h(grid.rows, 0, grid.columns);
    return FlowCollapsedBorderMetrics(
      cells: List.unmodifiable(cells),
      tableInsets: FlowTableBorderInsets(
        top: top,
        bottom: bottom,
        inlineStart: v(0, 0, grid.rows),
        inlineEnd: v(grid.columns, 0, grid.rows),
      ),
    );
  } on _InvalidMetrics {
    return null;
  }
}
