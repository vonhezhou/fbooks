import 'dart:async';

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
    this.onSelectionChanged,
    this.onSelectAll,
  });
  final TextRange? Function(int start, int end, String selectedText)
  resolveRange;
  final void Function(TextRange range, bool withNote)? onAnnotate;
  final Widget child;
  final ValueChanged<bool>? onSelectionChanged;
  final Future<void> Function()? onSelectAll;

  @override
  State<FlowTextSelection> createState() => _FlowTextSelectionState();
}

class _FlowTextSelectionState extends State<FlowTextSelection> {
  final _selection = StaticSelectionContainerDelegate();
  int? _modifierPointer;
  final _area = GlobalKey<SelectionAreaState>();
  bool _selectingAll = false;
  bool _hasContent = false;

  @override
  void initState() {
    super.initState();
    _selection.addListener(_selectionContentChanged);
  }

  void _selectionContentChanged() {
    final hasContent = _selection.value.hasContent;
    if (_hasContent == hasContent) return;
    _hasContent = hasContent;
    // 嵌套正文在帧末微任务注册时，外层区域会把更新留到下一帧；确保该帧被调度。
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _selectAll(SelectionChangedCause cause) async {
    if (_selectingAll) return;
    _selectingAll = true;
    try {
      await widget.onSelectAll?.call();
      await WidgetsBinding.instance.endOfFrame;
      // 嵌套选择容器还会在帧末微任务中登记新段落并重放旧端点，先排空再全选。
      await Future<void>.delayed(Duration.zero);
      if (mounted) _area.currentState?.selectableRegion.selectAll(cause);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).selectionPositionUnavailable,
            ),
          ),
        );
      }
    } finally {
      _selectingAll = false;
    }
  }

  @override
  void dispose() {
    _selection.removeListener(_selectionContentChanged);
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Actions(
    actions: widget.onSelectAll == null
        ? const {}
        : {
            SelectAllTextIntent: CallbackAction<SelectAllTextIntent>(
              onInvoke: (intent) {
                unawaited(_selectAll(SelectionChangedCause.keyboard));
                return null;
              },
            ),
          },
    child: SelectionArea(
      key: _area,
      onSelectionChanged: (content) {
        widget.onSelectionChanged?.call(content?.plainText.isNotEmpty == true);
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
            for (final item in state.contextMenuButtonItems)
              if (item.kind == ContextMenuButtonKind.selectAll &&
                  widget.onSelectAll != null)
                ContextMenuButtonItem(
                  kind: ContextMenuButtonKind.selectAll,
                  label: item.label,
                  onPressed: () {
                    state.hideToolbar();
                    unawaited(_selectAll(SelectionChangedCause.toolbar));
                  },
                )
              else
                item,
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
    ),
  );
}
