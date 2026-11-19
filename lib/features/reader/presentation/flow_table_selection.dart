import 'package:fbooks/features/reader/presentation/flow_table_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// 二维表格按源单元格顺序选文，RTL 列顺序及垂直对齐不改变正文顺序。
class FlowTableSelection extends StatefulWidget {
  const FlowTableSelection({super.key, required this.child});
  final Widget child;
  @override
  State<FlowTableSelection> createState() => _FlowTableSelectionState();
}

class _FlowTableSelectionState extends State<FlowTableSelection> {
  final _delegate = _TableSelectionDelegate();
  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer.maybeOf(context) == null
      ? widget.child
      : SelectionContainer(delegate: _delegate, child: widget.child);
}

class _TableSelectionDelegate extends StaticSelectionContainerDelegate {
  RenderFlowTableCell? _edgeTarget;
  ({SelectionEdgeUpdateEvent event, RenderFlowTableCell? target})? _startEdge;
  ({SelectionEdgeUpdateEvent event, RenderFlowTableCell? target})? _endEdge;

  RenderFlowTableCell? _target(Offset point) {
    if (!point.dx.isFinite || !point.dy.isFinite) return null;
    final cells = selectables.map(_cell).nonNulls.toSet();
    RenderFlowTableCell? nearest;
    var distance = double.infinity;
    for (final cell in cells) {
      final table = cell.parent;
      if (table is! RenderFlowTableLayout ||
          !table.paintBounds.contains(table.globalToLocal(point))) {
        continue;
      }
      final local = cell.globalToLocal(point);
      final dx = local.dx < 0
          ? -local.dx
          : local.dx > cell.size.width
          ? local.dx - cell.size.width
          : 0.0;
      final dy = local.dy < 0
          ? -local.dy
          : local.dy > cell.size.height
          ? local.dy - cell.size.height
          : 0.0;
      final squared = dx * dx + dy * dy;
      if (squared < distance) {
        nearest = cell;
        distance = squared;
        if (distance == 0) break;
      }
    }
    return nearest;
  }

  @override
  SelectionResult handleSelectionEdgeUpdate(SelectionEdgeUpdateEvent event) {
    final previous = _edgeTarget;
    _edgeTarget = _target(event.globalPosition);
    final edge = (event: event, target: _edgeTarget);
    if (event.type == SelectionEventType.startEdgeUpdate) {
      _startEdge = edge;
    } else {
      _endEdge = edge;
    }
    try {
      return super.handleSelectionEdgeUpdate(event);
    } finally {
      _edgeTarget = previous;
    }
  }

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) {
    if (event is! SelectionEdgeUpdateEvent) {
      _startEdge = null;
      _endEdge = null;
    }
    return super.dispatchSelectionEvent(event);
  }

  @override
  void ensureChildUpdated(Selectable selectable) {
    super.ensureChildUpdated(selectable);
    // Flutter 为刚进入选区的子节点重放另一端点，原始几何也必须按源码顺序映射。
    for (final edge in [_startEdge, _endEdge].nonNulls) {
      final adjusted = _adjustedEdge(selectable, edge.event, edge.target);
      if (adjusted != null) selectable.dispatchSelectionEvent(adjusted.event);
    }
  }

  ({SelectionEdgeUpdateEvent event, bool after})? _adjustedEdge(
    Selectable selectable,
    SelectionEdgeUpdateEvent event,
    RenderFlowTableCell? target,
  ) {
    final cell = _cell(selectable);
    if (target == null ||
        cell == null ||
        cell.parent != target.parent ||
        cell.sourceOrder == null ||
        target.sourceOrder == null ||
        cell.sourceOrder == target.sourceOrder) {
      return null;
    }
    final after = cell.sourceOrder! < target.sourceOrder!;
    final point = cell.localToGlobal(
      Offset(0, after ? cell.size.height + 1 : -1),
    );
    return (
      event: event.type == SelectionEventType.endEdgeUpdate
          ? SelectionEdgeUpdateEvent.forEnd(
              globalPosition: point,
              granularity: event.granularity,
            )
          : SelectionEdgeUpdateEvent.forStart(
              globalPosition: point,
              granularity: event.granularity,
            ),
      after: after,
    );
  }

  @override
  SelectionResult dispatchSelectionEventToChild(
    Selectable selectable,
    SelectionEvent event,
  ) {
    final adjusted = event is SelectionEdgeUpdateEvent
        ? _adjustedEdge(selectable, event, _edgeTarget)
        : null;
    if (adjusted != null) {
      // 跨行盒在垂直方向重叠；按命中单元格和源码顺序传递整个前／后单元格，
      // 不能让 RichText 用相邻列的几何位置截断逻辑范围。
      final result = super.dispatchSelectionEventToChild(
        selectable,
        adjusted.event,
      );
      return result == SelectionResult.pending
          ? result
          : adjusted.after
          ? SelectionResult.next
          : SelectionResult.previous;
    }
    return super.dispatchSelectionEventToChild(selectable, event);
  }

  RenderFlowTableCell? _cell(Selectable selectable) {
    RenderObject? object = switch (selectable) {
      RenderObject object => object,
      State state when state.mounted => state.context.findRenderObject(),
      _ => null,
    };
    while (object != null) {
      if (object is RenderFlowTableCell) return object;
      object = object.parent;
    }
    return null;
  }

  @override
  Comparator<Selectable> get compareOrder => (a, b) {
    final first = _cell(a);
    final second = _cell(b);
    if (first != null &&
        second != null &&
        first.parent == second.parent &&
        first.sourceOrder != null &&
        second.sourceOrder != null &&
        first.sourceOrder != second.sourceOrder) {
      return first.sourceOrder!.compareTo(second.sourceOrder!);
    }
    return super.compareOrder(a, b);
  };
}
