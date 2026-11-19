import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class FlowTextSelection extends StatefulWidget {
  const FlowTextSelection({
    super.key,
    required this.resolveRange,
    required this.onAnnotate,
    required this.child,
  });
  final TextRange? Function(int start, int end, String selectedText)
  resolveRange;
  final void Function(TextRange range, bool withNote)? onAnnotate;
  final Widget child;

  @override
  State<FlowTextSelection> createState() => _FlowTextSelectionState();
}

class _FlowTextSelectionState extends State<FlowTextSelection> {
  final _selection = StaticSelectionContainerDelegate();
  int? _modifierPointer;

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SelectionArea(
    onSelectionChanged: (content) {
      if (content?.plainText.isNotEmpty == true) {
        ReaderTapRegion.consumeTap(context);
      }
    },
    contextMenuBuilder: (context, state) {
      final l10n = AppLocalizations.of(context);
      void annotate(bool withNote) {
        // 嵌套容器可能在回调之后重放端点，文本与范围都在动作发生时读取。
        final selection = _selection.getSelection();
        final range = selection == null
            ? null
            : widget.resolveRange(
                selection.startOffset,
                selection.endOffset,
                _selection.getSelectedContent()?.plainText ?? '',
              );
        state.hideToolbar();
        if (range == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.selectionPositionUnavailable)),
          );
          return;
        }
        state.clearSelection();
        widget.onAnnotate!(range, withNote);
      }

      return AdaptiveTextSelectionToolbar.buttonItems(
        anchors: state.contextMenuAnchors,
        buttonItems: [
          ...state.contextMenuButtonItems,
          if (widget.onAnnotate != null)
            ContextMenuButtonItem(
              label: l10n.highlightSelection,
              onPressed: () => annotate(false),
            ),
          if (widget.onAnnotate != null)
            ContextMenuButtonItem(
              label: l10n.addNote,
              onPressed: () => annotate(true),
            ),
        ],
      );
    },
    child: SelectionContainer(
      delegate: _selection,
      child: Listener(
        onPointerDown: (event) {
          if (HardwareKeyboard.instance.isAltPressed) {
            _modifierPointer = event.pointer;
          }
        },
        onPointerUp: (event) {
          if (_modifierPointer == event.pointer) {
            ReaderTapRegion.consumeTap(context);
            _modifierPointer = null;
          }
        },
        onPointerCancel: (event) {
          if (_modifierPointer == event.pointer) _modifierPointer = null;
        },
        child: PageCurlDragRegion(child: widget.child),
      ),
    ),
  );
}
