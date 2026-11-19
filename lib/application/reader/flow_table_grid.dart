import 'dart:math' as math;

import 'package:fbooks/domain/reading/flow_document.dart';

class FlowTableCellPlacement {
  const FlowTableCellPlacement({
    required this.sourceRow,
    required this.sourceColumn,
    required this.row,
    required this.column,
    this.rowSpan = 1,
    this.columnSpan = 1,
  });
  final int sourceRow;
  final int sourceColumn;
  final int row;
  final int column;
  final int rowSpan;
  final int columnSpan;
}

class FlowTableGrid {
  const FlowTableGrid({
    required this.rows,
    required this.columns,
    required this.cells,
  });
  final int rows;
  final int columns;
  final List<FlowTableCellPlacement> cells;
}

class _Occupied {
  const _Occupied(this.start, this.end, this.until);
  final int start;
  final int end;
  final int until;
}

/// 只保存实际单元格区间，不按 rowspan × colspan 展开槽位。
/// 无元数据、重叠、结构不一致或列数超限时由调用方保留原矩阵呈现。
FlowTableGrid? buildFlowTableGrid(FlowTable table, {int minimumColumns = 0}) {
  const maxColumns = 4096;
  if (minimumColumns < 0 || minimumColumns > maxColumns) return null;
  final rows = table.rowLayout;
  if (rows.isEmpty) return null;
  final ends = List<int>.filled(rows.length, 0);
  var groupEnd = rows.length;
  for (var row = rows.length - 1; row >= 0; row--) {
    if (row == rows.length - 1 || rows[row].group != rows[row + 1].group) {
      groupEnd = row + 1;
    }
    ends[row] = groupEnd;
  }
  final active = <_Occupied>[];
  final cells = <FlowTableCellPlacement>[];
  var columns = minimumColumns;
  var nextSource = 0;
  for (var row = 0; row < rows.length; row++) {
    active.removeWhere((range) => range.until <= row);
    final source = rows[row].sourceIndex;
    final spans = rows[row].cells;
    if (source == null) {
      if (spans.isNotEmpty) return null;
      continue;
    }
    if (source != nextSource++ ||
        source >= table.rows.length ||
        spans.length != table.rows[source].length) {
      return null;
    }
    var column = 0;
    for (var index = 0; index < spans.length; index++) {
      while (true) {
        final occupied = active
            .where((range) => range.start <= column && column < range.end)
            .firstOrNull;
        if (occupied == null) break;
        column = occupied.end;
      }
      final span = spans[index];
      if (span.columnSpan < 1 ||
          span.columnSpan > 1000 ||
          span.rowSpan < 0 ||
          span.rowSpan > 65534) {
        return null;
      }
      final end = column + span.columnSpan;
      if (end > maxColumns ||
          active.any((range) => range.start < end && column < range.end)) {
        return null;
      }
      final height = span.rowSpan == 0
          ? ends[row] - row
          : math.min(span.rowSpan, ends[row] - row);
      cells.add(
        FlowTableCellPlacement(
          sourceRow: source,
          sourceColumn: index,
          row: row,
          column: column,
          rowSpan: height,
          columnSpan: span.columnSpan,
        ),
      );
      if (height > 1) active.add(_Occupied(column, end, row + height));
      columns = math.max(columns, end);
      column = end;
    }
  }
  if (nextSource != table.rows.length || cells.isEmpty) return null;
  return FlowTableGrid(
    rows: rows.length,
    columns: columns,
    cells: List.unmodifiable(cells),
  );
}
