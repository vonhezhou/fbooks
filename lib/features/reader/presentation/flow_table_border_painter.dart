import 'dart:math' as math;

import 'package:fbooks/application/reader/flow_collapsed_border.dart';
import 'package:fbooks/application/reader/flow_collapsed_border_grid.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:flutter/painting.dart';
import 'package:fbooks/features/reader/presentation/flow_border_pattern.dart';

class _LineWidths {
  final segments = <FlowTableBorderSegment>[];

  double at(int point) {
    var low = 0;
    var high = segments.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (segments[middle].start <= point) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    var width = 0.0;
    // 合法边段互不重叠；顶点最多同时落在前后两段。
    for (var index = math.max(0, low - 2); index < low; index++) {
      final segment = segments[index];
      if (point <= segment.end) {
        width = math.max(width, segment.winner.usedWidth / 2);
      }
    }
    return width;
  }
}

/// 共享边居中，交点延伸至相交边的半宽；浮雕明暗面使用受控色阶。
class FlowTableBorderPainter {
  FlowTableBorderPainter({
    required FlowCollapsedBorderGrid borders,
    required List<double> columns,
    required List<double> rows,
    required double logicalWidth,
    required bool rightToLeft,
    required Color foreground,
  }) {
    final horizontal = <int, _LineWidths>{};
    final vertical = <int, _LineWidths>{};
    for (final segment in borders.segments) {
      (segment.axis == FlowTableBorderAxis.horizontal ? horizontal : vertical)
          .putIfAbsent(segment.line, _LineWidths.new)
          .segments
          .add(segment);
    }
    for (final line in [...horizontal.values, ...vertical.values]) {
      line.segments.sort((a, b) => a.start.compareTo(b.start));
    }
    final ordered = borders.segments.toList()
      ..sort((a, b) {
        final strength = compareFlowCollapsedBorders(a.winner, b.winner);
        if (strength != 0) return strength;
        // 较强边后绘制；同级交点仍保持块／行内起侧所属盒优先。
        final row = b.winnerRow.compareTo(a.winnerRow);
        if (row != 0) return row;
        final column = b.winnerColumn.compareTo(a.winnerColumn);
        if (column != 0) return column;
        final axis = a.axis.index.compareTo(b.axis.index);
        if (axis != 0) return axis;
        final line = b.line.compareTo(a.line);
        return line == 0 ? b.start.compareTo(a.start) : line;
      });
    for (final segment in ordered) {
      final half = segment.winner.usedWidth / 2;
      if (half == 0) continue;
      final Rect rect;
      if (segment.axis == FlowTableBorderAxis.horizontal) {
        final start = vertical[segment.start]?.at(segment.line) ?? 0;
        final end = vertical[segment.end]?.at(segment.line) ?? 0;
        rect = Rect.fromLTRB(
          columns[segment.start] - start,
          rows[segment.line] - half,
          columns[segment.end] + end,
          rows[segment.line] + half,
        );
      } else {
        final start = horizontal[segment.start]?.at(segment.line) ?? 0;
        final end = horizontal[segment.end]?.at(segment.line) ?? 0;
        rect = Rect.fromLTRB(
          columns[segment.line] - half,
          rows[segment.start] - start,
          columns[segment.line] + half,
          rows[segment.end] + end,
        );
      }
      _edges.add((
        horizontal: segment.axis == FlowTableBorderAxis.horizontal,
        style: segment.winner.side.style,
        rect: rightToLeft
            ? Rect.fromLTRB(
                logicalWidth - rect.right,
                rect.top,
                logicalWidth - rect.left,
                rect.bottom,
              )
            : rect,
        color: segment.winner.side.color.argb == null
            ? foreground
            : Color(segment.winner.side.color.argb!),
      ));
    }
  }
  final _edges =
      <({Rect rect, Color color, bool horizontal, FlowBoxBorderStyle style})>[];

  void paint(Canvas canvas, Offset offset) {
    if (_edges.isEmpty) return;
    var bounds = _edges.first.rect;
    for (final edge in _edges.skip(1)) {
      bounds = bounds.expandToInclude(edge.rect);
    }
    bounds = bounds.shift(offset).intersect(canvas.getLocalClipBounds());
    if (bounds.isEmpty) return;
    // 在受当前裁剪限制的透明层中替换交点，避免半透明边重复叠色。
    canvas.saveLayer(bounds, Paint());
    final paint = Paint()
      ..isAntiAlias = false
      ..blendMode = BlendMode.src;
    final budget = FlowBorderPatternBudget();
    for (final edge in _edges) {
      final rect = edge.rect.shift(offset);
      final visible = rect.intersect(bounds);
      if (visible.isEmpty) continue;
      paint
        ..isAntiAlias = false
        ..color = edge.color;
      paintFlowBorderPattern(
        canvas,
        rect,
        visible: visible,
        horizontal: edge.horizontal,
        style: edge.style,
        paint: paint,
        budget: budget,
        replace: true,
        collapsed: true,
      );
    }
    canvas.restore();
  }
}
