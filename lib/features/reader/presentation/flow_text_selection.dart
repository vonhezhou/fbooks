import 'dart:async';

import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'
    show cupertinoTextSelectionHandleControls;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

class FlowTextSelection extends StatefulWidget {
  const FlowTextSelection({
    super.key,
    required this.resolveRange,
    required this.onAnnotate,
    required this.child,
    this.onSelectionChanged,
    this.onSelectAll,
    this.onSelectionPageTurn,
    this.selectionViewport,
    this.selectionEdgePosition,
    this.selectionRightToLeft = false,
    this.pageTurnContext,
  });
  final TextRange? Function(int start, int end, String selectedText)
  resolveRange;
  final void Function(TextRange range, bool withNote)? onAnnotate;
  final Widget child;
  final ValueChanged<bool>? onSelectionChanged;
  final Future<void> Function()? onSelectAll;
  final bool Function(int direction)? onSelectionPageTurn;
  final Rect? Function()? selectionViewport;
  final Offset Function(Offset position)? selectionEdgePosition;
  final bool selectionRightToLeft;
  final Object? pageTurnContext;

  @override
  State<FlowTextSelection> createState() => _FlowTextSelectionState();
}

class _FlowTextSelectionState extends State<FlowTextSelection> {
  late final _selection = _FlowSelectionDelegate(_adjustSelectionEdge);
  int? _modifierPointer;
  final _area = GlobalKey<SelectionAreaState>();
  bool _selectingAll = false;
  bool _hasContent = false;
  bool _watchingPointers = false;
  int? _handlePointer;
  bool _startHandle = false;
  Offset _pointerOrigin = Offset.zero;
  Offset _pointerPosition = Offset.zero;
  Offset _handleBias = Offset.zero;
  bool _handleMoved = false;
  Timer? _pageTurnTimer;
  int _edge = 0;
  bool _blockedEdge = false;
  bool _turningPage = false;
  int _dragGeneration = 0;

  @override
  void initState() {
    super.initState();
    _selection.addListener(_selectionContentChanged);
    _watchPointers();
  }

  @override
  void didUpdateWidget(covariant FlowTextSelection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageTurnContext != widget.pageTurnContext ||
        oldWidget.selectionRightToLeft != widget.selectionRightToLeft ||
        (oldWidget.onSelectionPageTurn == null) !=
            (widget.onSelectionPageTurn == null)) {
      _stopHandleDrag();
    }
    _watchPointers();
  }

  void _watchPointers() {
    final enabled = widget.onSelectionPageTurn != null;
    if (_watchingPointers == enabled) return;
    _watchingPointers = enabled;
    // 手柄在 Overlay 中，不经过正文 Listener，需观察同一指针的全局事件。
    if (enabled) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_handlePointerEvent);
    } else {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(
        _handlePointerEvent,
      );
    }
  }

  void _stopHandleDrag() {
    _pageTurnTimer?.cancel();
    _pageTurnTimer = null;
    _handlePointer = null;
    _handleMoved = false;
    _edge = 0;
    _blockedEdge = false;
    _dragGeneration++;
  }

  SelectionEdgeUpdateEvent _adjustSelectionEdge(
    SelectionEdgeUpdateEvent event,
  ) {
    final start = event.type == SelectionEventType.startEdgeUpdate;
    if (_handlePointer == null || start != _startHandle) return event;
    final position =
        widget.selectionEdgePosition?.call(event.globalPosition) ??
        event.globalPosition;
    return start
        ? SelectionEdgeUpdateEvent.forStart(
            globalPosition: position,
            granularity: event.granularity,
          )
        : SelectionEdgeUpdateEvent.forEnd(
            globalPosition: position,
            granularity: event.granularity,
          );
  }

  void _handlePointerEvent(PointerEvent event) {
    if (!mounted || widget.onSelectionPageTurn == null) return;
    if (event is PointerDownEvent) {
      if (_handlePointer != null) {
        _stopHandleDrag();
        return;
      }
      if (event.kind != PointerDeviceKind.touch) return;
      final platform = Theme.of(context).platform;
      if (platform != TargetPlatform.android &&
          platform != TargetPlatform.iOS) {
        return;
      }
      final controls = platform == TargetPlatform.iOS
          ? cupertinoTextSelectionHandleControls
          : materialTextSelectionHandleControls;
      final geometry = _selection.value;
      if (geometry.status != SelectionStatus.uncollapsed) return;
      var nearest = double.infinity;
      for (final start in [true, false]) {
        final point = start
            ? geometry.startSelectionPoint
            : geometry.endSelectionPoint;
        if (point == null) continue;
        final caret = MatrixUtils.transformPoint(
          _selection.getTransformTo(null),
          point.localPosition,
        );
        final size = controls.getHandleSize(point.lineHeight);
        final center =
            caret -
            controls.getHandleAnchor(point.handleType, point.lineHeight) +
            size.center(Offset.zero);
        final hit = Rect.fromCenter(center: center, width: 48, height: 48);
        final distance = (center - event.position).distanceSquared;
        if (!hit.contains(event.position) || distance >= nearest) continue;
        nearest = distance;
        _startHandle = start;
        _handleBias = caret - Offset(0, point.lineHeight / 2) - event.position;
      }
      if (!nearest.isFinite) return;
      _handlePointer = event.pointer;
      _pointerOrigin = _pointerPosition = event.position;
    } else if (event.pointer == _handlePointer) {
      if (event is PointerUpEvent || event is PointerCancelEvent) {
        _stopHandleDrag();
      } else if (event is PointerMoveEvent) {
        _pointerPosition = event.position;
        _handleMoved |=
            (event.position - _pointerOrigin).distance >= kTouchSlop;
        _armPageTurn();
      }
    }
  }

  int _edgeDirection() {
    final bounds = widget.selectionViewport?.call();
    if (bounds == null ||
        bounds.isEmpty ||
        _pointerPosition.dy < bounds.top ||
        _pointerPosition.dy > bounds.bottom) {
      return 0;
    }
    // 在页边内侧停留，离开页区或回到正文中间立即停止。
    if (_pointerPosition.dx >= bounds.left &&
        _pointerPosition.dx <= bounds.left + 24) {
      return widget.selectionRightToLeft ? 1 : -1;
    }
    if (_pointerPosition.dx <= bounds.right &&
        _pointerPosition.dx >= bounds.right - 24) {
      return widget.selectionRightToLeft ? -1 : 1;
    }
    return 0;
  }

  void _armPageTurn() {
    if (_handlePointer == null || !_handleMoved) return;
    final direction = _edgeDirection();
    if (_edge != direction) {
      _pageTurnTimer?.cancel();
      _pageTurnTimer = null;
      _edge = direction;
      _blockedEdge = false;
    }
    if (direction == 0 ||
        _blockedEdge ||
        _turningPage ||
        _pageTurnTimer != null) {
      return;
    }
    _pageTurnTimer = Timer(const Duration(milliseconds: 500), () {
      _pageTurnTimer = null;
      unawaited(_turnSelectionPage(direction, _dragGeneration));
    });
  }

  Future<void> _turnSelectionPage(int direction, int generation) async {
    if (!mounted ||
        generation != _dragGeneration ||
        _handlePointer == null ||
        direction != _edgeDirection()) {
      return;
    }
    final fixedPoint = _startHandle
        ? _selection.value.endSelectionPoint
        : _selection.value.startSelectionPoint;
    if (fixedPoint == null) {
      _blockedEdge = true;
      return;
    }
    final fixedLocal =
        fixedPoint.localPosition +
        Offset(
          // 右边界不属于 Rect.contains；轻微进入所选字形，避免 RTL 段尾误判。
          fixedPoint.handleType == TextSelectionHandleType.right ? -.01 : .01,
          -fixedPoint.lineHeight / 2,
        );
    if (widget.onSelectionPageTurn?.call(direction) != true) {
      _blockedEdge = true;
      return;
    }
    _turningPage = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(Duration.zero);
      if (!mounted || generation != _dragGeneration || _handlePointer == null) {
        return;
      }
      // 嵌套委托会用缓存的另一端屏幕坐标补齐新进入的段落。平移后先重基准该
      // 坐标，保持同一逻辑端点，避免跨段选文跳过段首；再更新正在拖动的一端。
      final fixedGlobal = MatrixUtils.transformPoint(
        _selection.getTransformTo(null),
        fixedLocal,
      );
      _selection.dispatchSelectionEvent(
        _startHandle
            ? SelectionEdgeUpdateEvent.forEnd(globalPosition: fixedGlobal)
            : SelectionEdgeUpdateEvent.forStart(globalPosition: fixedGlobal),
      );
      final position = _pointerPosition + _handleBias;
      _selection.dispatchSelectionEvent(
        _startHandle
            ? SelectionEdgeUpdateEvent.forStart(globalPosition: position)
            : SelectionEdgeUpdateEvent.forEnd(globalPosition: position),
      );
    } finally {
      _turningPage = false;
      if (mounted) _armPageTurn();
    }
  }

  void _selectionContentChanged() {
    if (_handlePointer != null &&
        _selection.value.status != SelectionStatus.uncollapsed) {
      _stopHandleDrag();
    }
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
    _stopHandleDrag();
    if (_watchingPointers) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(
        _handlePointerEvent,
      );
    }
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

class _FlowSelectionDelegate extends StaticSelectionContainerDelegate {
  _FlowSelectionDelegate(this.adjustEdge);
  final SelectionEdgeUpdateEvent Function(SelectionEdgeUpdateEvent) adjustEdge;

  @override
  void add(Selectable selectable) {
    super.add(selectable);
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void remove(Selectable selectable) {
    super.remove(selectable);
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) =>
      super.dispatchSelectionEvent(
        event is SelectionEdgeUpdateEvent ? adjustEdge(event) : event,
      );
}
