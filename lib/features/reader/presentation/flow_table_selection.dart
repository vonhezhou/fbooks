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
