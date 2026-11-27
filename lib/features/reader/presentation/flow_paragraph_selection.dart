import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// 跨段拖动以逻辑首尾传递，避免 RTL 段落中的 LTR 字形把垂直越界误判为前一段。
class FlowParagraphSelection extends StatefulWidget {
  const FlowParagraphSelection({super.key, required this.child});
  final Text child;

  @override
  State<FlowParagraphSelection> createState() => _FlowParagraphSelectionState();
}

class _FlowParagraphSelectionState extends State<FlowParagraphSelection> {
  final _paragraphKey = GlobalKey();
  late final _delegate = _VerticalParagraphSelectionDelegate(_paragraph);

  RenderParagraph? _paragraph() {
    RenderObject? object = _paragraphKey.currentContext?.findRenderObject();
    while (object is RenderProxyBox) {
      object = object.child;
    }
    return object is RenderParagraph ? object : null;
  }

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer.maybeOf(context) == null
      ? widget.child
      : SelectionContainer(
          delegate: _delegate,
          child: KeyedSubtree(key: _paragraphKey, child: widget.child),
        );
}

class _VerticalParagraphSelectionDelegate
    extends StaticSelectionContainerDelegate {
  _VerticalParagraphSelectionDelegate(this.paragraph);
  final RenderParagraph? Function() paragraph;

  @override
  SelectedContentRange? getSelection() {
    final range = super.getSelection();
    final text = paragraph()?.text.toPlainText();
    if (range == null ||
        text == null ||
        !text.startsWith('\ufffc') ||
        text.indexOf('\ufffc', 1) != -1 ||
        contentLength != text.length - 1) {
      return range;
    }
    // RTL 基线占位不属于可选内容。唯一文字片段仍报告包含前缀的段内
    // 偏移，父容器却按 contentLength 累加；先统一为可选文字坐标。
    return SelectedContentRange(
      startOffset: (range.startOffset - 1).clamp(0, contentLength),
      endOffset: (range.endOffset - 1).clamp(0, contentLength),
    );
  }

  @override
  SelectionResult handleSelectionEdgeUpdate(SelectionEdgeUpdateEvent event) {
    final box = paragraph();
    if (box == null || !box.hasSize || box.size.isEmpty) {
      return super.handleSelectionEdgeUpdate(event);
    }
    // Scrollable 用无穷点表示越过整个内容；矩阵变换该点会产生 NaN。
    final local = event.globalPosition == Offset.infinite
        ? const Offset(0, double.infinity)
        : box.globalToLocal(event.globalPosition);
    if (local.dy >= 0 && local.dy <= box.size.height) {
      return super.handleSelectionEdgeUpdate(event);
    }
    final after = local.dy > box.size.height;
    final text = box.text.toPlainText();
    final characters = CharacterRange.at(text, after ? text.length : 0);
    Offset? target;
    // 双向光标可能与零宽起点重合；从首尾完整字符的内部靠边位置传递端点，
    // 避免物理左／右边界被 TextPainter 反解为另一逻辑位置。
    while (after ? characters.moveBack() : characters.moveNext()) {
      if (characters.current == '\ufffc') continue;
      final start = characters.stringBeforeLength;
      final boxes = box.getBoxesForSelection(
        TextSelection(
          baseOffset: start,
          extentOffset: start + characters.current.length,
        ),
      );
      final visible = boxes.where((box) => !box.toRect().isEmpty).toList();
      if (visible.isEmpty) continue;
      final edge = after ? visible.last : visible.first;
      final rect = edge.toRect();
      final right = after == (edge.direction == TextDirection.ltr);
      target = box.localToGlobal(
        Offset(
          right ? rect.right - rect.width / 4 : rect.left + rect.width / 4,
          rect.center.dy,
        ),
      );
      break;
    }
    if (target == null) return super.handleSelectionEdgeUpdate(event);
    final adjusted = event.type == SelectionEventType.endEdgeUpdate
        ? SelectionEdgeUpdateEvent.forEnd(
            globalPosition: target,
            granularity: event.granularity,
          )
        : SelectionEdgeUpdateEvent.forStart(
            globalPosition: target,
            granularity: event.granularity,
          );
    super.handleSelectionEdgeUpdate(adjusted);
    return after ? SelectionResult.next : SelectionResult.previous;
  }
}
