import 'dart:math' as math;

import 'package:fbooks/application/reader/flow_collapsed_border.dart';
import 'package:fbooks/application/reader/flow_table_grid.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_document.dart';

enum FlowTableBorderAxis { horizontal, vertical }

class FlowTableBorderSegment {
  const FlowTableBorderSegment({
    required this.axis,
    required this.line,
    required this.start,
    required this.end,
    required this.winner,
    this.winnerRow = 0,
    this.winnerColumn = 0,
  });
  final FlowTableBorderAxis axis;
  final int line;
  final int start;
  final int end;
  final FlowCollapsedBorderCandidate winner;
  final int winnerRow, winnerColumn;
}

class FlowCollapsedBorderGrid {
  const FlowCollapsedBorderGrid({
    required this.rows,
    required this.columns,
    required this.segments,
  });
  final int rows;
  final int columns;
  final List<FlowTableBorderSegment> segments;
}

class _UnsupportedBorderGrid implements Exception {
  const _UnsupportedBorderGrid();
}

class _Interval {
  const _Interval(
    this.start,
    this.end,
    this.candidate,
    this.row,
    this.column,
    this.order,
  );
  final int start, end, row, column, order;
  final FlowCollapsedBorderCandidate candidate;
}

class _Events {
  final add = <_Interval>[];
  final remove = <_Interval>[];
  int blocked = 0;
}

class _SpanEvent {
  const _SpanEvent(this.line, this.cell, this.add);
  final int line;
  final FlowTableCellPlacement cell;
  final bool add;
}

/// 候选与跨格遮挡按区间扫描；预算超限或结构不一致时保留调用方原有呈现。
FlowCollapsedBorderGrid? buildFlowCollapsedBorderGrid(
  FlowTable table, {
  required FlowTableGrid grid,
  required double fontSize,
  required bool rootRightToLeft,
  double? rootFontSize,
}) {
  if (!table.collapsedBorders ||
      grid.rows < 1 ||
      grid.columns < 1 ||
      grid.columns > 4096 ||
      table.declaredColumns < 0 ||
      table.rowLayout.length != grid.rows ||
      !fontSize.isFinite ||
      fontSize <= 0 ||
      !(rootFontSize ?? fontSize).isFinite ||
      (rootFontSize ?? fontSize) <= 0) {
    return null;
  }
  try {
    return _Builder(
      table,
      grid,
      fontSize,
      rootFontSize ?? fontSize,
      rootRightToLeft,
    ).build();
  } on _UnsupportedBorderGrid {
    return null;
  }
}

class _Builder {
  _Builder(
    this.table,
    this.grid,
    this.fontSize,
    this.rootFontSize,
    this.rootRightToLeft,
  );
  final FlowTable table;
  final FlowTableGrid grid;
  final double fontSize, rootFontSize;
  final bool rootRightToLeft;
  final horizontal = <int, List<_Interval>>{};
  final vertical = <int, List<_Interval>>{};
  final segments = <FlowTableBorderSegment>[];
  var _intervalCount = 0;
  var _work = 0;
  void _tick([int amount = 1]) {
    _work += amount;
    if (_work > 1048576) throw const _UnsupportedBorderGrid();
  }

  FlowCollapsedBorderGrid build() {
    _box(
      FlowCollapsedBorderOrigin.table,
      0,
      grid.rows,
      0,
      grid.columns,
      table.decoration,
    );
    for (var row = 0; row < table.rowLayout.length; row++) {
      _box(
        FlowCollapsedBorderOrigin.row,
        row,
        row + 1,
        0,
        grid.columns,
        table.rowLayout[row].decoration,
      );
    }
    for (final track in table.rowGroups) {
      _box(
        FlowCollapsedBorderOrigin.rowGroup,
        track.start,
        track.start + track.span,
        0,
        grid.columns,
        track.decoration,
      );
    }
    for (final track in table.columnLayout) {
      _tick();
      if (track.start < 0 || track.span < 1) {
        throw const _UnsupportedBorderGrid();
      }
      if (track.start >= grid.columns) continue;
      _box(
        FlowCollapsedBorderOrigin.column,
        0,
        grid.rows,
        track.start,
        math.min(track.start + track.span, grid.columns),
        track.decoration,
      );
    }
    for (final track in table.columnGroups) {
      _tick();
      if (track.start < 0 || track.span < 1) {
        throw const _UnsupportedBorderGrid();
      }
      if (track.start >= grid.columns) continue;
      _box(
        FlowCollapsedBorderOrigin.columnGroup,
        0,
        grid.rows,
        track.start,
        math.min(track.start + track.span, grid.columns),
        track.decoration,
      );
    }
    for (final cell in grid.cells) {
      if (cell.sourceRow < 0 ||
          cell.sourceRow >= table.rows.length ||
          cell.sourceColumn < 0 ||
          cell.sourceColumn >= table.rows[cell.sourceRow].length) {
        throw const _UnsupportedBorderGrid();
      }
      final decoration =
          cell.sourceRow < table.cellStyles.length &&
              cell.sourceColumn < table.cellStyles[cell.sourceRow].length
          ? table.cellStyles[cell.sourceRow][cell.sourceColumn].decoration
          : null;
      _box(
        FlowCollapsedBorderOrigin.cell,
        cell.row,
        cell.row + cell.rowSpan,
        cell.column,
        cell.column + cell.columnSpan,
        decoration,
      );
    }
    _sweep(FlowTableBorderAxis.horizontal, horizontal);
    _sweep(FlowTableBorderAxis.vertical, vertical);
    return FlowCollapsedBorderGrid(
      rows: grid.rows,
      columns: grid.columns,
      segments: List.unmodifiable(segments),
    );
  }

  void _box(
    FlowCollapsedBorderOrigin origin,
    int top,
    int bottom,
    int start,
    int end,
    FlowDirectionalBoxDecoration? decoration,
  ) {
    _tick();
    if (top < 0 ||
        bottom <= top ||
        bottom > grid.rows ||
        start < 0 ||
        end <= start ||
        end > grid.columns) {
      throw const _UnsupportedBorderGrid();
    }
    if (decoration == null) return;
    final box = decoration.resolve(rootRightToLeft);
    final rtl = table.rightToLeft ?? rootRightToLeft;
    _add(horizontal, top, start, end, box.top, origin, top, start);
    _add(horizontal, bottom, start, end, box.bottom, origin, top, start);
    _add(
      vertical,
      start,
      top,
      bottom,
      rtl ? box.right : box.left,
      origin,
      top,
      start,
    );
    _add(
      vertical,
      end,
      top,
      bottom,
      rtl ? box.left : box.right,
      origin,
      top,
      start,
    );
  }

  void _add(
    Map<int, List<_Interval>> lines,
    int line,
    int start,
    int end,
    FlowBoxBorderSide side,
    FlowCollapsedBorderOrigin origin,
    int row,
    int column,
  ) {
    if (side.style == FlowBoxBorderStyle.none) return;
    final width = side.width.resolve(
      fontSize: fontSize,
      rootFontSize: rootFontSize,
      containingWidth: 0,
    );
    if (!width.isFinite || width < 0 || ++_intervalCount > 65536) {
      throw const _UnsupportedBorderGrid();
    }
    final candidate = FlowCollapsedBorderCandidate(
      side: side,
      width: width,
      origin: origin,
    );
    lines
        .putIfAbsent(line, () => [])
        .add(_Interval(start, end, candidate, row, column, _intervalCount));
  }

  void _sweep(FlowTableBorderAxis axis, Map<int, List<_Interval>> lines) {
    final spans = <_SpanEvent>[];
    for (final cell in grid.cells) {
      _tick();
      final span = axis == FlowTableBorderAxis.horizontal
          ? cell.rowSpan
          : cell.columnSpan;
      final first = axis == FlowTableBorderAxis.horizontal
          ? cell.row
          : cell.column;
      if (span > 1) {
        spans.add(_SpanEvent(first + 1, cell, true));
        spans.add(_SpanEvent(first + span, cell, false));
      }
    }
    spans.sort((a, b) => a.line.compareTo(b.line));
    final activeSpans = <FlowTableCellPlacement>{};
    var cursor = 0;
    final ordered = lines.keys.toList()..sort();
    for (final line in ordered) {
      while (cursor < spans.length && spans[cursor].line <= line) {
        _tick();
        final event = spans[cursor++];
        if (event.add) {
          activeSpans.add(event.cell);
        } else {
          activeSpans.remove(event.cell);
        }
      }
      final events = <int, _Events>{};
      _Events at(int point) => events.putIfAbsent(point, _Events.new);
      for (final interval in lines[line]!) {
        _tick();
        at(interval.start).add.add(interval);
        at(interval.end).remove.add(interval);
      }
      for (final cell in activeSpans) {
        _tick();
        final start = axis == FlowTableBorderAxis.horizontal
            ? cell.column
            : cell.row;
        final end =
            start +
            (axis == FlowTableBorderAxis.horizontal
                ? cell.columnSpan
                : cell.rowSpan);
        at(start).blocked++;
        at(end).blocked--;
      }
      final points = events.keys.toList()..sort();
      final active = <_Interval>{};
      var blocked = 0;
      for (var index = 0; index < points.length - 1; index++) {
        _tick();
        final point = points[index];
        final event = events[point]!;
        active.removeAll(event.remove);
        active.addAll(event.add);
        blocked += event.blocked;
        if (blocked > 0 || active.isEmpty) continue;
        _tick(active.length);
        final candidates = active.toList()
          ..sort((a, b) {
            final row = a.row.compareTo(b.row);
            if (row != 0) return row;
            final column = a.column.compareTo(b.column);
            return column == 0 ? a.order.compareTo(b.order) : column;
          });
        final winner = resolveFlowCollapsedBorder(
          candidates.map((c) => c.candidate),
        )!;
        final owner = candidates.firstWhere(
          (c) => identical(c.candidate, winner),
        );
        final end = points[index + 1];
        if (segments.isNotEmpty) {
          final last = segments.last;
          if (last.axis == axis &&
              last.line == line &&
              last.end == point &&
              identical(last.winner, winner)) {
            segments[segments.length - 1] = FlowTableBorderSegment(
              axis: axis,
              line: line,
              start: last.start,
              end: end,
              winner: winner,
              winnerRow: owner.row,
              winnerColumn: owner.column,
            );
            continue;
          }
        }
        if (segments.length >= 65536) throw const _UnsupportedBorderGrid();
        segments.add(
          FlowTableBorderSegment(
            axis: axis,
            line: line,
            start: point,
            end: end,
            winner: winner,
            winnerRow: owner.row,
            winnerColumn: owner.column,
          ),
        );
      }
    }
  }
}
