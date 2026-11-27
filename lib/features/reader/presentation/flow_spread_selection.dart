import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 把双页中的两份排版投影为同一份正文选区，避免拼接重复选文。
class FlowSpreadSelectionDelegate extends SelectionContainerDelegate
    with ChangeNotifier {
  FlowSpreadSelectionDelegate({required this.pageBounds}) {
    for (final page in _pages) {
      page.addListener(_changed);
    }
  }

  /// 每个逻辑页可见正文的全局矩形。
  final Rect? Function(bool second) pageBounds;

  /// 双页选择联动是否启用。
  bool enabled = false;
  final _pages = [
    _SpreadPageSelectionDelegate(),
    _SpreadPageSelectionDelegate(),
  ];

  /// 两侧正文选择树的登记代次，不包含普通端点移动。
  int get registrationRevision =>
      _pages.fold(0, (revision, page) => revision + page.registrationRevision);
  SelectionGeometry _geometry = const SelectionGeometry(
    status: SelectionStatus.none,
    hasContent: false,
  );
  bool _dispatching = false;
  bool _scheduled = false;
  bool _disposed = false;
  int _startPage = 0;
  int _endPage = 0;
  LayerLink? _startLink;
  LayerLink? _endLink;

  /// 提供指定逻辑页的完整正文选择委托。
  SelectionContainerDelegate pageDelegate(bool second) =>
      _pages[second ? 1 : 0];

  Offset _between(Offset point, int from, int to) => MatrixUtils.transformPoint(
    _pages[to].getTransformTo(null),
    MatrixUtils.transformPoint(
      _pages[from].getTransformTo(null)..invert(),
      point,
    ),
  );

  /// 目标是否位于逻辑后一页所在的半幅。
  bool isSecondPage(Offset point) {
    final first = pageBounds(false);
    final second = pageBounds(true);
    if (first == null || second == null) return false;
    final middle = (first.center.dx + second.center.dx) / 2;
    return second.center.dx > first.center.dx
        ? point.dx >= middle
        : point.dx <= middle;
  }

  /// 把后一页的屏幕位置投到前一份完整正文的排版坐标。
  Offset canonicalPosition(Offset point) =>
      isSecondPage(point) ? _between(point, 1, 0) : point;

  /// 将前一份正文中的全局字形矩形投到两侧实际可见页。
  List<Rect> visibleRects(Rect canonical) {
    final result = <Rect>[];
    for (var i = 0; i < 2; i++) {
      final bounds = pageBounds(i == 1);
      if (bounds == null) continue;
      final projected = i == 0
          ? canonical
          : Rect.fromPoints(
              _between(canonical.topLeft, 0, 1),
              _between(canonical.bottomRight, 0, 1),
            );
      final visible = projected.intersect(bounds);
      if (!visible.isEmpty) result.add(visible);
    }
    return result;
  }

  /// 在翻页或布局后重新投影手柄和可见选文。
  void layoutDidChange() => _changed();

  SelectionEvent _mapEvent(SelectionEvent event, Offset Function(Offset) map) =>
      switch (event) {
        SelectionEdgeUpdateEvent() =>
          event.type == SelectionEventType.startEdgeUpdate
              ? SelectionEdgeUpdateEvent.forStart(
                  globalPosition: map(event.globalPosition),
                  granularity: event.granularity,
                )
              : SelectionEdgeUpdateEvent.forEnd(
                  globalPosition: map(event.globalPosition),
                  granularity: event.granularity,
                ),
        SelectWordSelectionEvent() => SelectWordSelectionEvent(
          globalPosition: map(event.globalPosition),
        ),
        SelectParagraphSelectionEvent() => SelectParagraphSelectionEvent(
          globalPosition: map(event.globalPosition),
          absorb: event.absorb,
        ),
        DirectionallyExtendSelectionEvent() => event.copyWith(
          dx: map(Offset(event.dx, 0)).dx,
        ),
        _ => event,
      };

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) {
    _dispatching = true;
    try {
      final canonical = _mapEvent(event, canonicalPosition);
      final result = _pages.first.dispatchSelectionEvent(canonical);
      if (pageBounds(true) != null) {
        _pages.last.dispatchSelectionEvent(
          _mapEvent(canonical, (point) => _between(point, 0, 1)),
        );
      }
      return result;
    } finally {
      _dispatching = false;
      _updateGeometry();
    }
  }

  @override
  int get contentLength => _pages.first.contentLength;

  @override
  SelectedContent? getSelectedContent() => _pages.first.getSelectedContent();

  @override
  SelectedContentRange? getSelection() => _pages.first.getSelection();

  @override
  SelectionGeometry get value => _geometry;

  void _changed() {
    if (!enabled || _dispatching || _scheduled || _disposed) return;
    _scheduled = true;
    WidgetsBinding.instance.ensureVisualUpdate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!_disposed) _updateGeometry();
    });
  }

  void _updateGeometry() {
    if (!enabled) return;
    final source = _pages.first.value;
    final hasContent = _pages.any((page) => page.value.hasContent);
    final inverse = getTransformTo(null)..invert();
    SelectionPoint? point(bool start) {
      SelectionPoint? fallback;
      for (var i = 0; i < _pages.length; i++) {
        final bounds = pageBounds(i == 1);
        if (bounds == null) continue;
        final geometry = _pages[i].value;
        final edge = start
            ? geometry.startSelectionPoint
            : geometry.endSelectionPoint;
        if (edge == null) continue;
        final global = MatrixUtils.transformPoint(
          _pages[i].getTransformTo(null),
          edge.localPosition,
        );
        final projected = SelectionPoint(
          localPosition: MatrixUtils.transformPoint(inverse, global),
          lineHeight: edge.lineHeight,
          handleType: edge.handleType,
        );
        fallback ??= projected;
        if (bounds
            .inflate(.01)
            .contains(global - Offset(0, edge.lineHeight / 2))) {
          if (start) {
            _startPage = i;
          } else {
            _endPage = i;
          }
          return projected;
        }
      }
      if (start) {
        _startPage = 0;
      } else {
        _endPage = 0;
      }
      return fallback;
    }

    final rects = <Rect>[];
    for (var i = 0; i < _pages.length; i++) {
      final bounds = pageBounds(i == 1);
      if (bounds == null) continue;
      final transform = _pages[i].getTransformTo(null);
      for (final rect in _pages[i].value.selectionRects) {
        final visible = MatrixUtils.transformRect(
          transform,
          rect,
        ).intersect(bounds);
        if (!visible.isEmpty) {
          rects.add(MatrixUtils.transformRect(inverse, visible));
        }
      }
    }
    final geometry = SelectionGeometry(
      status: source.status,
      hasContent: hasContent,
      startSelectionPoint: source.status == SelectionStatus.none
          ? null
          : point(true),
      endSelectionPoint: source.status == SelectionStatus.none
          ? null
          : point(false),
      selectionRects: source.status == SelectionStatus.none ? const [] : rects,
    );
    if (geometry == _geometry) return;
    _geometry = geometry;
    _pushLinks();
    notifyListeners();
  }

  @override
  void pushHandleLayers(LayerLink? startHandle, LayerLink? endHandle) {
    _startLink = startHandle;
    _endLink = endHandle;
    _pushLinks();
  }

  void _pushLinks() {
    for (var i = 0; i < _pages.length; i++) {
      _pages[i].pushHandleLayers(
        _geometry.status != SelectionStatus.none && _startPage == i
            ? _startLink
            : null,
        _geometry.status != SelectionStatus.none && _endPage == i
            ? _endLink
            : null,
      );
    }
  }

  @override
  void add(Selectable selectable) => _changed();

  @override
  void remove(Selectable selectable) => _changed();

  @override
  void dispose() {
    _disposed = true;
    for (final page in _pages) {
      page.removeListener(_changed);
      page.dispose();
    }
    super.dispose();
  }
}

class _SpreadPageSelectionDelegate extends StaticSelectionContainerDelegate {
  int registrationRevision = 0;

  @override
  void add(Selectable selectable) {
    super.add(selectable);
    registrationRevision++;
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void remove(Selectable selectable) {
    super.remove(selectable);
    registrationRevision++;
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}
