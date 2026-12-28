import 'dart:async';

import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/flow_selection_boundary.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'
    show cupertinoTextSelectionHandleControls;
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

TextSelectionControls flowSelectionHandleControls(
  BuildContext context,
  StaticSelectionContainerDelegate selection, {
  bool cupertino = false,
}) {
  final controls = cupertino
      ? cupertinoTextSelectionHandleControls
      : materialTextSelectionHandleControls;
  Offset handleCenter(SelectionPoint point) {
    final caret = MatrixUtils.transformPoint(
      selection.getTransformTo(null),
      point.localPosition,
    );
    return caret -
        controls.getHandleAnchor(point.handleType, point.lineHeight) +
        controls.getHandleSize(point.lineHeight).center(Offset.zero);
  }

  bool acceptHandleHit(Offset position, Offset center) {
    if (!context.mounted) return false;
    final geometry = selection.value;
    final start = geometry.startSelectionPoint;
    final end = geometry.endSelectionPoint;
    if (start == null || end == null) return true;
    final first = handleCenter(start);
    final last = handleCenter(end);
    // 两个 48px 扩展区重叠时，各自只接收离自身中心更近的指针。
    // 不能让 Overlay 中后绘制的另一手柄抢走实际点击的手柄。
    final isStart =
        (center - first).distanceSquared < (center - last).distanceSquared;
    final nearerStart =
        (position - first).distanceSquared < (position - last).distanceSquared;
    return isStart == nearerStart;
  }

  return _FlowSelectionControls(controls, acceptHandleHit);
}

// 让手柄原有的最小触摸区独占命中，避免透明扩展区同时把指针传给正文，
// 导致滚动／翻页识别器抢走慢速拖动。扩大布局并平移锚点，图形位置保持不变。
class _FlowSelectionControls extends EmptyTextSelectionControls
    with TextSelectionHandleControls {
  _FlowSelectionControls(this.controls, this.acceptsHit);
  final TextSelectionControls controls;
  final bool Function(Offset position, Offset center) acceptsHit;

  Offset _padding(double lineHeight) {
    final size = controls.getHandleSize(lineHeight);
    return Offset(
      (kMinInteractiveDimension - size.width).clamp(0, double.infinity) / 2,
      (kMinInteractiveDimension - size.height).clamp(0, double.infinity) / 2,
    );
  }

  @override
  Size getHandleSize(double textLineHeight) {
    final size = controls.getHandleSize(textLineHeight);
    final padding = _padding(textLineHeight);
    return Size(size.width + padding.dx * 2, size.height + padding.dy * 2);
  }

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) =>
      controls.getHandleAnchor(type, textLineHeight) + _padding(textLineHeight);

  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textHeight, [
    VoidCallback? onTap,
  ]) {
    final padding = _padding(textHeight);
    return _FlowHandleHitRegion(
      acceptsHit: acceptsHit,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: padding.dx,
            vertical: padding.dy,
          ),
          child: controls.buildHandle(context, type, textHeight, onTap),
        ),
      ),
    );
  }
}

class _FlowHandleHitRegion extends SingleChildRenderObjectWidget {
  const _FlowHandleHitRegion({required this.acceptsHit, required super.child});
  final bool Function(Offset position, Offset center) acceptsHit;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlowHandleHitRegion(
        acceptsHit,
        context.findAncestorStateOfType<RawGestureDetectorState>(),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFlowHandleHitRegion renderObject,
  ) {
    renderObject
      ..acceptsHit = acceptsHit
      ..detector = context.findAncestorStateOfType<RawGestureDetectorState>();
  }
}

class _RenderFlowHandleHitRegion extends RenderProxyBox {
  _RenderFlowHandleHitRegion(this.acceptsHit, this.detector);
  bool Function(Offset position, Offset center) acceptsHit;
  RawGestureDetectorState? detector;
  RawGestureDetectorState? _configuredDetector;
  bool _acceptsPointer = true;

  @override
  void performLayout() {
    super.performLayout();
    final owner = detector;
    if (owner == null || owner == _configuredDetector) return;
    final gestures = owner.widget.gestures;
    final factory = gestures[PanGestureRecognizer];
    if (factory is! GestureRecognizerFactory<PanGestureRecognizer>) return;
    // SDK 外层是 translucent：内层拒绝命中后仍会把其 Pan 加入竞争。
    // 用公开的布局期替换接口给原识别器加按钮过滤，回调和设备约束沿用 SDK。
    // 首次布局尚无在途手势，只替换一次；后续重建复用同类型识别器。
    final prototype = factory.constructor();
    final debugOwner = prototype.debugOwner;
    final devices = prototype.supportedDevices;
    final buttonsFilter = prototype.allowedButtonsFilter;
    prototype.dispose();
    owner.replaceGestureRecognizers({
      for (final entry in gestures.entries)
        if (entry.key != PanGestureRecognizer) entry.key: entry.value,
    });
    owner.replaceGestureRecognizers({
      ...gestures,
      PanGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
            () => PanGestureRecognizer(
              debugOwner: debugOwner,
              supportedDevices: devices,
              allowedButtonsFilter: (buttons) =>
                  _acceptsPointer && buttonsFilter(buttons),
            ),
            factory.initializer,
          ),
    });
    _configuredDetector = owner;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    _acceptsPointer = acceptsHit(
      localToGlobal(position),
      localToGlobal(size.center(Offset.zero)),
    );
    return _acceptsPointer && super.hitTest(result, position: position);
  }
}

/// 正文登记期间，与保留的原始选文快照对应的规范范围。
///
/// 新正文的索引不能解析旧快照的局部偏移；恢复完成后返回 `null`。
abstract interface class FlowSelectionSnapshot {
  TextRange? get retainedSourceRange;
}

class FlowTextSelection extends StatefulWidget {
  const FlowTextSelection({
    super.key,
    required this.resolveRange,
    required this.onAnnotate,
    required this.child,
    this.selectionText,
    this.onSelectionChanged,
    this.onSelectAll,
    this.onSelectionPageTurn,
    this.onSelectionBoundary,
    this.selectionPosition,
    this.selectionRects,
    this.selectionContentRange,
    this.selectionRegistrationRevision,
    this.selectionNavigationContext,
    this.selectionViewport,
    this.selectionEdgePosition,
    this.selectionRightToLeft = false,
    this.selectionScroll = false,
    this.selectionBodyPaging = false,
    this.pageTurnContext,
  });
  final TextRange? Function(int start, int end, String selectedText)
  resolveRange;
  final void Function(TextRange range, bool withNote)? onAnnotate;
  final String? Function(TextRange range)? selectionText;
  final Widget child;
  final ValueChanged<bool>? onSelectionChanged;
  final Future<void> Function()? onSelectAll;
  final bool Function(int direction)? onSelectionPageTurn;
  final Future<bool> Function(FlowSelectionBoundaryRequest)?
  onSelectionBoundary;
  final Offset? Function(int offset, bool start)? selectionPosition;
  final List<Rect> Function(TextRange range)? selectionRects;
  final TextRange? selectionContentRange;

  /// 嵌套正文选择树的额外登记代次。
  final int Function()? selectionRegistrationRevision;
  final Object? selectionNavigationContext;
  final Rect? Function()? selectionViewport;
  final Offset Function(Offset position)? selectionEdgePosition;
  final bool selectionRightToLeft;
  final bool selectionScroll;

  /// 完整正文中的同指针拖选是否允许页边翻页。
  final bool selectionBodyPaging;
  final Object? pageTurnContext;

  @override
  State<FlowTextSelection> createState() => _FlowTextSelectionState();
}

class FlowDictionary {
  static const _dictionary = MethodChannel('fbooks/dictionary');
  bool _lookingUp = false;

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  Future<void> lookup(
    BuildContext context,
    String? selection,
    bool Function() current, {
    ValueChanged<String>? onMessage,
  }) async {
    if (_lookingUp) return;
    final l10n = AppLocalizations.of(context);
    final term = selection?.trim();
    bool active() =>
        context.mounted &&
        current() &&
        ModalRoute.of(context)?.isCurrent == true;

    void report(String message) {
      if (!active()) return;
      if (onMessage != null) return onMessage(message);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }

    if (term == null) return report(l10n.selectionPositionUnavailable);
    if (term.isEmpty || term.characters.length > 64 || term.contains('\n')) {
      return report(l10n.dictionaryShortSelection);
    }
    _lookingUp = true;
    try {
      // iOS 直接展示系统面板，macOS 返回本地词典的纯文本释义。
      final response = await _dictionary.invokeMethod<Object>('lookup', term);
      if (!context.mounted || !active()) return;
      if (response == true) return;
      if (response is! String || response.trim().isEmpty) {
        return report(l10n.dictionaryNoResult);
      }
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(term),
          content: Text(response),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.close),
            ),
          ],
        ),
      );
    } on PlatformException {
      report(l10n.dictionaryUnavailable);
    } on MissingPluginException {
      report(l10n.dictionaryUnavailable);
    } finally {
      _lookingUp = false;
    }
  }
}

class _FlowTextSelectionState extends State<FlowTextSelection> {
  final _dictionary = FlowDictionary();

  Future<void> _lookup(TextRange range) {
    final navigation = widget.selectionNavigationContext;
    return _dictionary.lookup(
      context,
      widget.selectionText?.call(range),
      () => navigation == widget.selectionNavigationContext,
    );
  }

  late final _selection = _FlowSelectionDelegate(
    _adjustSelectionEdge,
    _selectionCleared,
  );
  late final _materialControls = flowSelectionHandleControls(
    context,
    _selection,
  );

  bool _updatingSourceRects = false;
  int? _modifierPointer;
  final _area = GlobalKey<SelectionAreaState>();
  bool _selectingAll = false;
  bool _hasContent = false;
  bool _watchingPointers = false;
  int? _handlePointer;
  PointerDownEvent? _textPointerDown;
  TextGranularity? _dragGranularity;
  TextRange? _textOrigin;
  TextGranularity? _textOriginGranularity;
  bool _startHandle = false;
  Offset _pointerOrigin = Offset.zero;
  Offset _pointerPosition = Offset.zero;
  Offset _handleBias = Offset.zero;
  bool _handleMoved = false;
  TextRange? _dragRange;
  bool _dragRangeReversed = false;
  Timer? _pageTurnTimer;
  int _edge = 0;
  bool _blockedEdge = false;
  bool _turningPage = false;
  int _dragGeneration = 0;
  FlowSelectionBoundaryRequest? _boundaryRequest;
  Completer<void>? _boundaryFinished;
  bool _discardBoundaryRestore = false;
  bool _restoringRange = false;
  Offset? _boundaryMovedPosition;
  TextGranularity? _boundaryMovedGranularity;

  @override
  void initState() {
    super.initState();
    _selection.addListener(_selectionContentChanged);
    _watchPointers();
  }

  @override
  void didUpdateWidget(covariant FlowTextSelection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.selectionContentRange;
    final after = widget.selectionContentRange;
    final expanding =
        _boundaryRequest != null &&
        !_discardBoundaryRestore &&
        before != null &&
        after != null &&
        before.chapterKey == after.chapterKey &&
        before.revision == after.revision &&
        after.start <= before.start &&
        after.end >= before.end &&
        (_boundaryRequest!.coordinatesCommitted ||
            after.start < before.start ||
            after.end > before.end);
    if (oldWidget.selectionNavigationContext !=
            widget.selectionNavigationContext ||
        (oldWidget.pageTurnContext != widget.pageTurnContext && !expanding) ||
        oldWidget.selectionRightToLeft != widget.selectionRightToLeft ||
        (oldWidget.onSelectionPageTurn == null) !=
            (widget.onSelectionPageTurn == null)) {
      final cancelledBoundary = _boundaryRequest != null;
      _stopHandleDrag(discardBoundary: true);
      if (cancelledBoundary) {
        unawaited(_clearNavigatedBoundary(_dragGeneration));
      }
    }
    _watchPointers();
  }

  Future<void> _clearNavigatedBoundary(int generation) async {
    // 保留 SelectionArea 的手柄识别器，待新正文登记完毕再清理旧原始端点。
    await _settleSelectionRegistration();
    if (mounted && generation == _dragGeneration && _discardBoundaryRestore) {
      _area.currentState?.selectableRegion.clearSelection();
    }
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

  void _stopHandleDrag({bool discardBoundary = false}) {
    _boundaryRequest?.cancel();
    if (discardBoundary) {
      _discardBoundaryRestore = true;
      _selection.releaseSelection();
    }
    _pageTurnTimer?.cancel();
    _pageTurnTimer = null;
    _handlePointer = null;
    _selection.endHandleDrag();
    _textPointerDown = null;
    _dragGranularity = null;
    _textOrigin = null;
    _textOriginGranularity = null;
    _handleMoved = false;
    _dragRange = null;
    _edge = 0;
    _blockedEdge = false;
    _dragGeneration++;
    widget.onSelectionChanged?.call(
      _selection.liveContent?.plainText.isNotEmpty == true,
    );
  }

  void _selectionCleared() {
    // 鼠标新选区先清理旧选区，再派发端点；尚未接管的正文指针保留，
    // 已开始的拖选则按正常取消路径终止。
    final pending = _handlePointer == null ? _textPointerDown : null;
    _stopHandleDrag(discardBoundary: true);
    _textPointerDown = pending;
  }

  SelectionEdgeUpdateEvent _adjustSelectionEdge(
    SelectionEdgeUpdateEvent event,
  ) {
    final start = event.type == SelectionEventType.startEdgeUpdate;
    final down = _textPointerDown;
    if (!_restoringRange && !_turningPage && !start && down != null) {
      // 只在 SDK 真正接受正文选文手势后跟踪。普通按下／滚动不发选择端点，
      // 不会因此获得自动翻页或读取能力。
      if (_handlePointer == null) {
        if (event.granularity == TextGranularity.word ||
            event.granularity == TextGranularity.paragraph) {
          _textOrigin = _resolvedRange();
          _textOriginGranularity = event.granularity;
        }
        _handlePointer = down.pointer;
        _startHandle = false;
        _pointerOrigin = down.position;
        _handleBias = Offset.zero;
        _rememberDragRange();
      }
      _pointerPosition = event.globalPosition;
      _dragGranularity = event.granularity;
      _handleMoved |=
          (_pointerPosition - _pointerOrigin).distance >= kTouchSlop;
    }
    if (_restoringRange || _handlePointer == null || start != _startHandle) {
      return event;
    }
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
      if (_handlePointer != null ||
          (_textPointerDown != null &&
              _textPointerDown!.pointer != event.pointer)) {
        _stopHandleDrag();
        return;
      }
      if (_textPointerDown?.pointer == event.pointer) return;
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
      _selection.beginHandleDrag();
      _pointerOrigin = _pointerPosition = event.position;
      _rememberDragRange();
    } else if (event.pointer == _handlePointer) {
      if (event is PointerUpEvent || event is PointerCancelEvent) {
        _stopHandleDrag();
      } else if (event is PointerMoveEvent) {
        _pointerPosition = event.position;
        if (!_turningPage) _rememberDragRange();
        // 全局路由在 SDK 本次指针派发之后运行，只记录真实移动的意图，
        // 不把下一帧选择树登记时回放的旧端点当作用户输入。
        if (_selection.hasRetainedSelection && !_restoringRange) {
          _boundaryMovedPosition = event.position + _handleBias;
          _boundaryMovedGranularity = _dragGranularity;
        }
        _handleMoved |=
            (event.position - _pointerOrigin).distance >= kTouchSlop;
        _armPageTurn();
      }
    } else if (event.pointer == _textPointerDown?.pointer &&
        (event is PointerUpEvent || event is PointerCancelEvent)) {
      _textPointerDown = null;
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
    if (widget.selectionScroll) {
      if (_pointerPosition.dx < bounds.left ||
          _pointerPosition.dx > bounds.right) {
        return 0;
      }
      if (_pointerPosition.dy <= bounds.top + 24) return -1;
      if (_pointerPosition.dy >= bounds.bottom - 24) return 1;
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
    if (_selection.value.status != SelectionStatus.uncollapsed) {
      _pageTurnTimer?.cancel();
      _pageTurnTimer = null;
      return;
    }
    final direction = _edgeDirection();
    if (_edge != direction) {
      _boundaryRequest?.cancel();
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
    _turningPage = true;
    final navigation = widget.selectionNavigationContext;
    _discardBoundaryRestore = false;
    TextRange? sourceRange = _resolvedRange();
    final initialRaw = _selection.liveSelection;
    var sourceReversed =
        initialRaw != null && initialRaw.startOffset > initialRaw.endOffset;
    if (sourceRange == null && _dragRange != null) {
      sourceRange = _dragRange;
      sourceReversed = _dragRangeReversed;
      // 跨过固定端时 SDK 可暂时只选中空白；沿用本次拖动已验证的范围，
      // 先恢复两端身份，不能把屏幕坐标误当作正文中的固定端。
      _selection.retainSelection(null);
      final restored = _restoreSourceRange(
        sourceRange!,
        reversed: sourceReversed,
      );
      _selection.releaseSelection();
      if (!restored) {
        _blockedEdge = true;
        _turningPage = false;
        return;
      }
    }
    try {
      if (widget.onSelectionPageTurn?.call(direction) != true) {
        sourceRange = _resolvedRange();
        if (sourceRange == null || widget.onSelectionBoundary == null) {
          _blockedEdge = true;
          return;
        }
        final request = FlowSelectionBoundaryRequest(
          direction: direction,
          range: sourceRange,
        );
        _boundaryRequest = request;
        _boundaryFinished = Completer<void>();
        _discardBoundaryRestore = false;
        final expanded = await widget.onSelectionBoundary!(request);
        if (!expanded) {
          _blockedEdge = request.isActive;
          return;
        }
        if (!mounted) return;
        // 新正文尚未绘制，记录等待读取期间最后实际建立的范围。
        final committed = _resolvedRange();
        if (committed != null) sourceRange = committed;
        final raw = _selection.liveSelection;
        sourceReversed = raw != null && raw.startOffset > raw.endOffset;
        final shift = request.coordinateShift;
        if (shift != 0) {
          TextRange? translated(TextRange? range) => range == null
              ? null
              : TextRange(
                  chapterKey: range.chapterKey,
                  revision: range.revision,
                  start: range.start + shift,
                  end: range.end + shift,
                  version: range.version,
                );
          sourceRange = translated(sourceRange)!;
          _textOrigin = translated(_textOrigin);
          _dragRange = translated(_dragRange);
        }
        _boundaryMovedPosition = null;
        _boundaryMovedGranularity = null;
        _selection.retainSelection(sourceRange);
        await _settleSelectionRegistration();
        if (!mounted ||
            _discardBoundaryRestore ||
            navigation != widget.selectionNavigationContext) {
          return;
        }

        if (!_restoreSourceRange(sourceRange, reversed: sourceReversed)) {
          _blockedEdge = true;
          return;
        }
        // 绘制与选择登记可能分处不同微任务。真实移动命中的新字形当时
        // 尚未加入选择树，稳定后重放最后一次指针意图；松手也保留该次更新。
        if (_boundaryMovedPosition != null) {
          _replaySelectionMove();
          sourceRange = _resolvedRange() ?? sourceRange;
          final latestRaw = _selection.liveSelection;
          sourceReversed =
              latestRaw != null && latestRaw.startOffset > latestRaw.endOffset;
        }
        _selection.releaseSelection();
        // 提交后松手仍恢复已建立的选区，但不再自动移动端点或翻页。
        if (generation != _dragGeneration ||
            _handlePointer == null ||
            direction != _edgeDirection()) {
          return;
        }
        // 小窗可能仍放得进当前末页：更新可见选文，并允许下次停留继续读取，
        // 不能把页数未增长误作整个章节已到边界。
        widget.onSelectionPageTurn?.call(direction);
      }
      if (!mounted || generation != _dragGeneration || _handlePointer == null) {
        return;
      }
      // 切页和选中端点在同一同步步骤提交；不能等下一帧才更新端点，
      // 否则在两者之间松手，会把已提交的新页留成没有活动选文的空页。
      // 嵌套委托会用缓存的另一端屏幕坐标补齐新进入的段落。平移后先重基准该
      // 坐标，保持同一逻辑端点，避免跨段选文跳过段首；再更新正在拖动的一端。
      final fixedGlobal = sourceRange == null
          ? MatrixUtils.transformPoint(
              _selection.getTransformTo(null),
              fixedLocal,
            )
          : widget.selectionPosition?.call(
              _startHandle != sourceReversed
                  ? sourceRange.end
                  : sourceRange.start,
              _startHandle == sourceReversed,
            );
      if (fixedGlobal == null) {
        _blockedEdge = true;
        return;
      }
      _selection.dispatchSelectionEvent(
        _startHandle
            ? SelectionEdgeUpdateEvent.forEnd(globalPosition: fixedGlobal)
            : SelectionEdgeUpdateEvent.forStart(globalPosition: fixedGlobal),
      );
      final position = _pointerPosition + _handleBias;
      _selection.dispatchSelectionEvent(
        _startHandle
            ? SelectionEdgeUpdateEvent.forStart(
                globalPosition: position,
                granularity: _dragGranularity,
              )
            : SelectionEdgeUpdateEvent.forEnd(
                globalPosition: position,
                granularity: _dragGranularity,
              ),
      );
      final accepted = _resolvedRange();
      final acceptedRaw = _selection.liveSelection;
      if (accepted == null || acceptedRaw == null) {
        _blockedEdge = true;
        return;
      }
      final acceptedReversed = acceptedRaw.startOffset > acceptedRaw.endOffset;
      _boundaryMovedPosition = null;
      _boundaryMovedGranularity = null;
      _selection.retainSelection(accepted);
      await _settleSelectionRegistration();
      if (!mounted ||
          _discardBoundaryRestore ||
          navigation != widget.selectionNavigationContext) {
        return;
      }
      // 平移／登记可重放旧屏幕端点，不能把回放后的 live range 当作新输入。
      // 恢复同一同步步骤已接受的规范范围，再应用期间真实指针的最后一次移动。
      if (!_restoreSourceRange(accepted, reversed: acceptedReversed)) {
        _blockedEdge = true;
        return;
      }
      _replaySelectionMove();
      _rememberDragRange();
    } finally {
      _boundaryMovedPosition = null;
      _boundaryMovedGranularity = null;
      if (mounted) _selection.releaseSelection();
      _boundaryRequest = null;
      final finished = _boundaryFinished;
      _boundaryFinished = null;
      if (finished != null && !finished.isCompleted) finished.complete();
      _turningPage = false;
      if (mounted) {
        widget.onSelectionChanged?.call(
          _selection.value.status == SelectionStatus.uncollapsed,
        );
        _armPageTurn();
      }
    }
  }

  void _rememberDragRange() {
    if (_handlePointer == null) return;
    final range = _resolvedRange();
    final raw = _selection.liveSelection;
    if (range == null || raw == null) return;
    _dragRange = range;
    _dragRangeReversed = raw.startOffset > raw.endOffset;
  }

  void _replaySelectionMove() {
    final position = _boundaryMovedPosition;
    if (position == null) return;
    _selection.dispatchSelectionEvent(
      _startHandle
          ? SelectionEdgeUpdateEvent.forStart(
              globalPosition: position,
              granularity: _boundaryMovedGranularity,
            )
          : SelectionEdgeUpdateEvent.forEnd(
              globalPosition: position,
              granularity: _boundaryMovedGranularity,
            ),
    );
  }

  TextRange? _resolvedRange() {
    final raw = _selection.liveSelection;
    return raw == null
        ? null
        : widget.resolveRange(
            raw.startOffset,
            raw.endOffset,
            _selection.liveContent?.plainText ?? '',
          );
  }

  bool _restoreSourceRange(TextRange range, {required bool reversed}) {
    // 规范范围有序，但 SDK 端点可反向；保留指针所拖端的身份，否则越过
    // 另一端后补窗会把活动端当成固定端。
    final start = widget.selectionPosition?.call(
      reversed ? range.end : range.start,
      !reversed,
    );
    final end = widget.selectionPosition?.call(
      reversed ? range.start : range.end,
      reversed,
    );
    if (start == null || end == null) return false;
    final origin = _textOrigin;
    final originPoint = origin == null
        ? null
        : widget.selectionPosition?.call(origin.start, true);
    if (origin != null && originPoint == null) return false;
    _restoringRange = true;
    try {
      // 新正文的嵌套委托仍缓存旧屏幕端点；先清理内部选择，再从规范范围
      // 建立两端，保留对外快照，避免离屏的固定端与旧端点混用。
      _selection.resetLiveSelection();
      // 清理旧端点也会清除 SDK 的起始词／段落身份。先重新登记起始边界，
      // 再恢复实际范围，后续同一指针反向拖回时仍须包含整个起始词／段落。
      if (originPoint != null) {
        _selection.dispatchSelectionEvent(
          _textOriginGranularity == TextGranularity.paragraph
              ? SelectParagraphSelectionEvent(globalPosition: originPoint)
              : SelectWordSelectionEvent(globalPosition: originPoint),
        );
      }
      _selection.dispatchSelectionEvent(
        SelectionEdgeUpdateEvent.forStart(globalPosition: start),
      );
      _selection.dispatchSelectionEvent(
        SelectionEdgeUpdateEvent.forEnd(globalPosition: end),
      );
    } finally {
      _restoringRange = false;
    }
    final restored = _resolvedRange();
    return restored?.start == range.start && restored?.end == range.end;
  }

  Future<void> _settleSelectionRegistration() async {
    (int, int?) revision;
    do {
      revision = (
        _selection.registrationRevision,
        widget.selectionRegistrationRevision?.call(),
      );
      WidgetsBinding.instance.ensureVisualUpdate();
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.value();
    } while (mounted &&
        revision !=
            (
              _selection.registrationRevision,
              widget.selectionRegistrationRevision?.call(),
            ));
  }

  void _selectionContentChanged() {
    _selection.rememberHandleGeometry();
    if (widget.selectionRects != null && !_updatingSourceRects) {
      _updatingSourceRects = true;
      unawaited(_updateSourceRects());
    }
    if (_handlePointer != null &&
        !_restoringRange &&
        !(_textPointerDown?.pointer == _handlePointer &&
            _selection.value.status == SelectionStatus.collapsed) &&
        _selection.value.status != SelectionStatus.uncollapsed) {
      _stopHandleDrag();
    }
    final hasContent = _selection.value.hasContent;
    if (_hasContent == hasContent) return;
    _hasContent = hasContent;
    // 嵌套正文在帧末微任务注册时，外层区域会把更新留到下一帧；确保该帧被调度。
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _updateSourceRects() async {
    // 子委托通知期间范围索引仍在变化，帧后登记稳定再读取，避免重入。
    await _settleSelectionRegistration();
    _updatingSourceRects = false;
    if (!mounted || _selection.hasRetainedSelection || _restoringRange) return;
    final range = _resolvedRange();
    _selection.setSourceRects(
      range == null ? const [] : widget.selectionRects?.call(range) ?? const [],
    );
  }

  Future<void> _selectAll(SelectionChangedCause cause) async {
    if (_selectingAll) return;
    _selectingAll = true;
    try {
      await widget.onSelectAll?.call();
      await _settleSelectionRegistration();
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

  TextSelectionToolbarAnchors _visibleMenuAnchors(SelectableRegionState state) {
    final anchors = state.contextMenuAnchors;
    final bounds = widget.selectionViewport?.call();
    if (bounds == null || bounds.isEmpty) return anchors;
    final primaryVisible = bounds.contains(anchors.primaryAnchor);
    final secondary = anchors.secondaryAnchor;
    final secondaryVisible = secondary != null && bounds.contains(secondary);
    if (primaryVisible && (secondary == null || secondaryVisible)) {
      // 长选区的首尾都可见时，SDK 仍可能因首端上方不足而把菜单放到
      // 末端下方的屏外。跨越大半视口时使用中心，为菜单保留显示空间。
      if (secondary != null &&
          (secondary.dy - anchors.primaryAnchor.dy).abs() > bounds.height / 2) {
        return TextSelectionToolbarAnchors(primaryAnchor: bounds.center);
      }
      return anchors;
    }
    // 滚动正文的布局矩形可能远高于屏幕；菜单使用可见端或视口中心，
    // 避免 SDK 按整段正文裁剪锚点后把菜单放到屏外。
    return TextSelectionToolbarAnchors(
      primaryAnchor: primaryVisible
          ? anchors.primaryAnchor
          : secondaryVisible
          ? secondary
          : bounds.center,
    );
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
      selectionControls: switch (Theme.of(context).platform) {
        TargetPlatform.android || TargetPlatform.fuchsia => _materialControls,
        _ => null,
      },
      onSelectionChanged: (content) {
        widget.onSelectionChanged?.call(
          (_boundaryRequest != null && !_discardBoundaryRestore) ||
              (_handlePointer != null && _handleMoved && _dragRange != null) ||
              content?.plainText.isNotEmpty == true,
        );
        if (content?.plainText.isNotEmpty == true) {
          ReaderTapRegion.consumeTap(context);
        }
      },
      contextMenuBuilder: (context, state) {
        final l10n = AppLocalizations.of(context);
        Future<void> useSelection(ValueChanged<TextRange> action) async {
          final navigation = widget.selectionNavigationContext;
          final finished = _boundaryFinished;
          // 已提交的正文先完成范围恢复；尚未提交的在途 I/O 则可取消，
          // 不能阻塞用户对现有正文中有效选区的批注。
          if (_selection.hasRetainedSelection && finished != null) {
            await finished.future;
          }
          if (!mounted ||
              navigation != widget.selectionNavigationContext ||
              state != _area.currentState?.selectableRegion) {
            return;
          }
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
            ScaffoldMessenger.of(this.context).showSnackBar(
              SnackBar(content: Text(l10n.selectionPositionUnavailable)),
            );
            return;
          }
          action(range);
        }

        void annotate(bool withNote) {
          unawaited(
            useSelection((range) {
              state.clearSelection();
              widget.onAnnotate!(range, withNote);
            }),
          );
        }

        return AdaptiveTextSelectionToolbar.buttonItems(
          anchors: _visibleMenuAnchors(state),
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
            if (widget.selectionText != null && _dictionary.supported)
              ContextMenuButtonItem(
                label: l10n.lookupSelection,
                onPressed: () => useSelection(_lookup),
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
            if ((widget.onSelectionBoundary != null ||
                    widget.selectionBodyPaging) &&
                _handlePointer == null &&
                _textPointerDown == null &&
                event.buttons == kPrimaryButton &&
                (event.kind == PointerDeviceKind.touch ||
                    event.kind == PointerDeviceKind.mouse)) {
              _textPointerDown = event;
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

class _FlowSelectionDelegate extends StaticSelectionContainerDelegate
    implements FlowSelectionSnapshot {
  _FlowSelectionDelegate(this.adjustEdge, this.onClear);
  final VoidCallback onClear;
  List<Rect>? _sourceRects;
  final SelectionEdgeUpdateEvent Function(SelectionEdgeUpdateEvent) adjustEdge;
  int registrationRevision = 0;
  SelectionGeometry? _retainedGeometry;
  SelectedContent? _retainedContent;
  SelectedContentRange? _retainedRange;
  @override
  TextRange? retainedSourceRange;

  SelectionGeometry? _handleGeometry;
  bool _draggingHandle = false;

  void beginHandleDrag() {
    _draggingHandle = true;
    rememberHandleGeometry();
  }

  void rememberHandleGeometry() {
    if (_draggingHandle && super.value.status == SelectionStatus.uncollapsed) {
      _handleGeometry = super.value;
    }
  }

  void endHandleDrag() {
    final wasCollapsed =
        _handleGeometry != null &&
        super.value.status == SelectionStatus.collapsed;
    _draggingHandle = false;
    _handleGeometry = null;
    if (wasCollapsed) notifyListeners();
  }

  bool get hasRetainedSelection => _retainedGeometry != null;

  SelectedContent? get liveContent => super.getSelectedContent();
  SelectedContentRange? get liveSelection => super.getSelection();

  void setSourceRects(List<Rect> rects) {
    final transform = rects.isEmpty ? null : (getTransformTo(null)..invert());
    final local = [
      for (final rect in rects) MatrixUtils.transformRect(transform!, rect),
    ];
    if (listEquals(_sourceRects, local)) return;
    _sourceRects = local;
    notifyListeners();
  }

  void resetLiveSelection() {
    super.dispatchSelectionEvent(const ClearSelectionEvent());
  }

  void retainSelection(TextRange? sourceRange) {
    retainedSourceRange = sourceRange;
    _retainedContent = super.getSelectedContent();
    _retainedRange = super.getSelection();
    _retainedGeometry = _liveGeometry;
  }

  void releaseSelection() {
    if (_retainedGeometry == null) return;
    _retainedGeometry = null;
    _retainedContent = null;
    _retainedRange = null;
    retainedSourceRange = null;
    notifyListeners();
  }

  // 新正文登记时内部原始偏移会重排；完成规范范围恢复前，对外原子保留
  // 原选文、范围和几何，避免 SDK 清掉手柄或把暂态当作用户移动端点。
  @override
  SelectionGeometry get value {
    final retained = _retainedGeometry;
    if (retained != null) return retained;
    return _liveGeometry;
  }

  SelectionGeometry get _liveGeometry {
    // 手柄越过固定端的同一步可短暂折叠。保留最后可见几何以维持
    // Overlay 手势与窗口选区租约，原始范围／选文仍报告 SDK 实际结果。
    final current = super.value;
    final geometry =
        _draggingHandle && current.status == SelectionStatus.collapsed
        ? _handleGeometry ?? current
        : current;
    if (geometry.status != SelectionStatus.uncollapsed ||
        geometry.selectionRects.isNotEmpty ||
        _sourceRects == null) {
      return geometry;
    }
    // SDK 反向嵌套选择可能未收集到矩形；补充帧后验证的真实字形投影。
    return geometry.copyWith(selectionRects: _sourceRects!);
  }

  @override
  SelectedContent? getSelectedContent() =>
      _retainedGeometry == null ? super.getSelectedContent() : _retainedContent;

  @override
  SelectedContentRange? getSelection() =>
      _retainedGeometry == null ? super.getSelection() : _retainedRange;

  @override
  void add(Selectable selectable) {
    _sourceRects = null;
    super.add(selectable);
    registrationRevision++;
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void remove(Selectable selectable) {
    _sourceRects = null;
    super.remove(selectable);
    registrationRevision++;
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) {
    final hadSourceRects = _sourceRects != null;
    _sourceRects = null;
    if (event is ClearSelectionEvent) onClear();
    final result = super.dispatchSelectionEvent(
      event is SelectionEdgeUpdateEvent ? adjustEdge(event) : event,
    );
    if (hadSourceRects) notifyListeners();
    return result;
  }
}
