import 'dart:math' as math;

import 'package:fbooks/application/reader/flow_table_grid.dart';
import 'package:fbooks/application/reader/flow_collapsed_table_layout.dart';
import 'package:fbooks/features/reader/presentation/flow_table_border_painter.dart';
import 'package:fbooks/features/reader/presentation/flow_pattern_border.dart';

import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/features/reader/presentation/reader_background_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';

/// 列宽不计循环百分比；使用值保留独立的最终表宽，避免把可见溢出再次计入百分比。
class FlowTableCellConstraints extends BoxConstraints {
  const FlowTableCellConstraints({
    required double width,
    required this.tableWidth,
    double? rowHeight,
    this.rowBaseline,
  }) : super(
         minWidth: width,
         maxWidth: width,
         minHeight: rowHeight ?? 0,
         maxHeight: rowHeight ?? double.infinity,
       );
  final double tableWidth;
  final double? rowBaseline;

  @override
  bool operator ==(Object other) =>
      other is FlowTableCellConstraints &&
      super == other &&
      tableWidth == other.tableWidth &&
      rowBaseline == other.rowBaseline;
  @override
  int get hashCode => Object.hash(super.hashCode, tableWidth, rowBaseline);
}

class FlowTableLayout extends MultiChildRenderObjectWidget {
  const FlowTableLayout({
    super.key,
    required this.columns,
    required this.textDirection,
    this.horizontalSpacing = 0,
    this.verticalSpacing = 0,
    this.grid,
    this.collapsedLayout,
    this.foreground = Colors.black,
    this.rowMinimumHeights = const [],
    this.columnMinimumWidths = const [],
    required super.children,
  }) : assert(columns > 0),
       assert(horizontalSpacing >= 0 && horizontalSpacing < double.infinity),
       assert(verticalSpacing >= 0 && verticalSpacing < double.infinity);
  final int columns;
  final TextDirection textDirection;
  final double horizontalSpacing;
  final double verticalSpacing;
  final FlowTableGrid? grid;
  final FlowCollapsedTableLayout? collapsedLayout;
  final Color foreground;
  final List<double> rowMinimumHeights;
  final List<double> columnMinimumWidths;
  @override
  RenderFlowTableLayout createRenderObject(BuildContext context) =>
      RenderFlowTableLayout(
        columns: columns,
        textDirection: textDirection,
        horizontalSpacing: collapsedLayout == null ? horizontalSpacing : 0,
        verticalSpacing: collapsedLayout == null ? verticalSpacing : 0,
        grid: collapsedLayout?.grid ?? grid,
        collapsedLayout: collapsedLayout,
        foreground: foreground,
        rowMinimumHeights: rowMinimumHeights,
        columnMinimumWidths: columnMinimumWidths,
      );
  @override
  void updateRenderObject(
    BuildContext context,
    RenderFlowTableLayout renderObject,
  ) => renderObject.update(
    columns,
    textDirection,
    collapsedLayout == null ? horizontalSpacing : 0,
    collapsedLayout == null ? verticalSpacing : 0,
    collapsedLayout?.grid ?? grid,
    collapsedLayout,
    foreground,
    rowMinimumHeights,
    columnMinimumWidths,
  );
}

class _TableParentData extends ContainerBoxParentData<RenderBox> {
  int sourceOrder = 0;
}

class _TableGeometry {
  _TableGeometry(this.widths, this.heights, this.baselines);
  final List<double> widths;
  final List<double> heights;
  final List<double?> baselines;
  late final List<double> columnOffsets = _prefix(widths);
  late final List<double> rowOffsets = _prefix(heights);
  static List<double> _prefix(List<double> values) {
    final result = <double>[0];
    for (final value in values) {
      result.add(result.last + value);
    }
    return result;
  }
}

class RenderFlowTableLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TableParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TableParentData> {
  RenderFlowTableLayout({
    required this._columns,
    required this._textDirection,
    this._horizontalSpacing = 0,
    this._verticalSpacing = 0,
    this._grid,
    this._collapsedLayout,
    this._foreground = Colors.black,
    List<double> rowMinimumHeights = const [],
    List<double> columnMinimumWidths = const [],
  }) : assert(rowMinimumHeights.every((value) => value >= 0 && value.isFinite)),
       assert(
         columnMinimumWidths.every((value) => value >= 0 && value.isFinite),
       ),
       _rowMinimumHeights = List.unmodifiable(rowMinimumHeights),
       _columnMinimumWidths = List.unmodifiable(columnMinimumWidths);
  int _columns;
  TextDirection _textDirection;
  double _horizontalSpacing;
  double _verticalSpacing;
  FlowTableGrid? _grid;
  FlowCollapsedTableLayout? _collapsedLayout;
  Color _foreground;
  List<double> _rowMinimumHeights;
  List<double> _columnMinimumWidths;
  FlowTableBorderPainter? _borderPainter;
  Offset _borderShift = Offset.zero;
  EdgeInsets get _outer {
    final value = _collapsedLayout?.metrics.tableInsets;
    if (value == null) return EdgeInsets.zero;
    final rtl = _textDirection == TextDirection.rtl;
    return EdgeInsets.fromLTRB(
      rtl ? value.inlineEnd : value.inlineStart,
      value.top,
      rtl ? value.inlineStart : value.inlineEnd,
      value.bottom,
    );
  }

  double get _spacingWidth =>
      (_columns + 1) * _horizontalSpacing + _outer.horizontal;
  double _logicalWidth = 0;
  Rect _paintBounds = Rect.zero;
  double? _baselineDistance;
  double get logicalWidth => _logicalWidth;

  void update(
    int columns,
    TextDirection direction,
    double horizontalSpacing,
    double verticalSpacing,
    FlowTableGrid? grid,
    FlowCollapsedTableLayout? collapsedLayout,
    Color foreground, [
    List<double> rowMinimumHeights = const [],
    List<double> columnMinimumWidths = const [],
  ]) {
    assert(rowMinimumHeights.every((value) => value >= 0 && value.isFinite));
    assert(columnMinimumWidths.every((value) => value >= 0 && value.isFinite));
    if (_columns == columns &&
        _textDirection == direction &&
        _horizontalSpacing == horizontalSpacing &&
        _verticalSpacing == verticalSpacing &&
        _grid == grid &&
        _collapsedLayout == collapsedLayout &&
        _foreground == foreground &&
        listEquals(_rowMinimumHeights, rowMinimumHeights) &&
        listEquals(_columnMinimumWidths, columnMinimumWidths)) {
      return;
    }
    _columns = columns;
    _textDirection = direction;
    _horizontalSpacing = horizontalSpacing;
    _verticalSpacing = verticalSpacing;
    _grid = grid;
    _collapsedLayout = collapsedLayout;
    _foreground = foreground;
    _rowMinimumHeights = List.unmodifiable(rowMinimumHeights);
    _columnMinimumWidths = List.unmodifiable(columnMinimumWidths);
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TableParentData) {
      child.parentData = _TableParentData();
    }
  }

  List<RenderBox> get _cells {
    assert(_grid == null || _grid!.columns == _columns);
    final result = <RenderBox>[];
    for (
      RenderBox? child = firstChild;
      child != null;
      child = childAfter(child)
    ) {
      result.add(child);
    }
    assert(
      _grid == null
          ? result.length % _columns == 0
          : result.length == _grid!.cells.length,
    );
    return result;
  }

  List<FlowTableCellPlacement> _positions(List<RenderBox> cells) =>
      _grid?.cells ??
      [
        for (var i = 0; i < cells.length; i++)
          FlowTableCellPlacement(
            sourceRow: i ~/ _columns,
            sourceColumn: i % _columns,
            row: i ~/ _columns,
            column: i % _columns,
          ),
      ];

  List<double> _widths(List<RenderBox> cells, {bool minimum = false}) {
    final positions = _positions(cells);
    final widths = List<double>.generate(
      _columns,
      (index) =>
          index < _columnMinimumWidths.length ? _columnMinimumWidths[index] : 0,
    );
    final intrinsic = [
      for (final cell in cells)
        minimum
            ? cell.getMinIntrinsicWidth(double.infinity)
            : cell.getMaxIntrinsicWidth(double.infinity),
    ];
    final ordered = List<int>.generate(cells.length, (i) => i)
      ..sort((a, b) {
        final order = positions[a].columnSpan.compareTo(
          positions[b].columnSpan,
        );
        return order == 0 ? a.compareTo(b) : order;
      });
    for (final index in ordered) {
      final position = positions[index];
      var current = _horizontalSpacing * (position.columnSpan - 1);
      for (
        var col = position.column;
        col < position.column + position.columnSpan;
        col++
      ) {
        current += widths[col];
      }
      final extra =
          math.max(0.0, intrinsic[index] - current) / position.columnSpan;
      if (extra == 0) continue;
      for (
        var col = position.column;
        col < position.column + position.columnSpan;
        col++
      ) {
        widths[col] += extra;
      }
    }
    return widths;
  }

  List<double> _usedWidths(List<RenderBox> cells, BoxConstraints constraints) {
    final widths = _widths(cells);
    final hasMinimum =
        _columnMinimumWidths.isNotEmpty ||
        cells.any(
          (cell) =>
              cell is RenderFlowTableCell && cell._style.minimumWidth != null,
        );
    final minima = hasMinimum ? _widths(cells, minimum: true) : null;
    var minimum = 0.0;
    if (minima != null) {
      for (var index = 0; index < widths.length; index++) {
        widths[index] = math.max(widths[index], minima[index]);
        minimum += minima[index];
      }
    }
    final natural = widths.fold(0.0, (a, b) => a + b);
    final used = math.max(
      minimum,
      constraints.constrainWidth(natural + _spacingWidth) - _spacingWidth,
    );
    if (used == natural) return widths;
    if (minima != null && used < natural) {
      final fraction = (used - minimum) / (natural - minimum);
      return [
        for (var index = 0; index < widths.length; index++)
          minima[index] + (widths[index] - minima[index]) * fraction,
      ];
    }
    return [
      for (final width in widths)
        natural == 0 ? used / _columns : width * used / natural,
    ];
  }

  @override
  double computeMinIntrinsicWidth(double height) => _cells.isEmpty
      ? 0
      : _widths(_cells, minimum: true).fold(0.0, (a, b) => a + b) +
            _spacingWidth;
  @override
  double computeMaxIntrinsicWidth(double height) => _cells.isEmpty
      ? 0
      : _widths(_cells).fold(0.0, (a, b) => a + b) + _spacingWidth;

  _TableGeometry _measure(
    List<RenderBox> cells,
    BoxConstraints constraints, {
    required bool dry,
  }) {
    final positions = _positions(cells);
    final widths = _usedWidths(cells, constraints);
    final prefix = _TableGeometry._prefix(widths);
    final tableWidth = prefix.last + _spacingWidth;
    final rows = _grid?.rows ?? cells.length ~/ _columns;
    final heights = List<double>.generate(
      rows,
      (index) =>
          index < _rowMinimumHeights.length ? _rowMinimumHeights[index] : 0,
    );
    final before = List<double?>.filled(rows, null);
    final after = List<double>.filled(rows, 0);
    final measured = <Size>[];
    for (var index = 0; index < cells.length; index++) {
      final position = positions[index];
      final cell = cells[index];
      final cellConstraints = FlowTableCellConstraints(
        width:
            prefix[position.column + position.columnSpan] -
            prefix[position.column] +
            _horizontalSpacing * (position.columnSpan - 1),
        tableWidth: tableWidth,
      );
      final Size size;
      if (dry) {
        size = cell.getDryLayout(cellConstraints);
      } else {
        cell.layout(cellConstraints, parentUsesSize: true);
        size = cell.size;
      }
      measured.add(size);
      if (position.rowSpan == 1) {
        heights[position.row] = math.max(heights[position.row], size.height);
      }
      if (cell is RenderFlowTableCell &&
          cell.verticalAlignment == FlowTableCellVerticalAlignment.baseline) {
        final baseline = dry
            ? cell.getDryBaseline(cellConstraints, TextBaseline.alphabetic)
            : cell.getDistanceToBaseline(
                TextBaseline.alphabetic,
                onlyReal: true,
              );
        if (baseline != null) {
          before[position.row] = math.max(before[position.row] ?? 0, baseline);
          if (position.rowSpan == 1) {
            after[position.row] = math.max(
              after[position.row],
              size.height - baseline,
            );
          }
        }
      }
    }
    for (var row = 0; row < rows; row++) {
      heights[row] = math.max(heights[row], (before[row] ?? 0) + after[row]);
    }
    // CSS 2 不规定跨行额外高度的分配；受控自动行将缺额均分，已有最小行高不缩减。
    final spanning =
        List<int>.generate(
          cells.length,
          (i) => i,
        ).where((i) => positions[i].rowSpan > 1).toList()..sort((a, b) {
          final order = positions[a].rowSpan.compareTo(positions[b].rowSpan);
          return order == 0 ? a.compareTo(b) : order;
        });
    for (final index in spanning) {
      final position = positions[index];
      var current = _verticalSpacing * (position.rowSpan - 1);
      for (
        var row = position.row;
        row < position.row + position.rowSpan;
        row++
      ) {
        current += heights[row];
      }
      final extra =
          math.max(0.0, measured[index].height - current) / position.rowSpan;
      if (extra == 0) continue;
      for (
        var row = position.row;
        row < position.row + position.rowSpan;
        row++
      ) {
        heights[row] += extra;
      }
    }
    return _TableGeometry(widths, heights, before);
  }

  FlowTableCellConstraints _constraintsFor(
    _TableGeometry geometry,
    FlowTableCellPlacement position,
  ) {
    final x = geometry.columnOffsets;
    final y = geometry.rowOffsets;
    return FlowTableCellConstraints(
      width:
          x[position.column + position.columnSpan] -
          x[position.column] +
          _horizontalSpacing * (position.columnSpan - 1),
      tableWidth: x.last + _spacingWidth,
      rowHeight:
          y[position.row + position.rowSpan] -
          y[position.row] +
          _verticalSpacing * (position.rowSpan - 1),
      rowBaseline: geometry.baselines[position.row],
    );
  }

  Offset _offsetFor(
    _TableGeometry geometry,
    FlowTableCellPlacement position,
    double width,
  ) {
    final x = geometry.columnOffsets;
    final y = geometry.rowOffsets;
    final left =
        x[position.column] +
        _horizontalSpacing * (position.column + 1) +
        (_textDirection == TextDirection.rtl ? _outer.right : _outer.left);
    return Offset(
      _textDirection == TextDirection.rtl
          ? x.last + _spacingWidth - left - width
          : left,
      y[position.row] + _verticalSpacing * (position.row + 1) + _outer.top,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final cells = _cells;
    if (cells.isEmpty) return constraints.constrain(Size.zero);
    final positions = _positions(cells);
    final geometry = _measure(cells, constraints, dry: true);
    final width = geometry.columnOffsets.last + _spacingWidth;
    final height =
        geometry.rowOffsets.last +
        _verticalSpacing * (geometry.heights.length + 1) +
        _outer.vertical;
    var bounds = Rect.fromLTWH(0, 0, width, height);
    for (var index = 0; index < cells.length; index++) {
      final cell = cells[index];
      final cellConstraints = _constraintsFor(geometry, positions[index]);
      final box = cell is RenderFlowTableCell
          ? cell.getDryScrollBounds(cellConstraints)
          : Offset.zero & cell.getDryLayout(cellConstraints);
      bounds = bounds.expandToInclude(
        box.shift(
          _offsetFor(geometry, positions[index], cellConstraints.maxWidth),
        ),
      );
    }
    return constraints.constrain(
      Size(bounds.right - math.min(0.0, bounds.left), height),
    );
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeDryLayout(BoxConstraints.tightForFinite(width: width)).height;
  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);
  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final cells = _cells;
    if (cells.isEmpty) return null;
    final positions = _positions(cells);
    final first = positions.indexWhere((position) => position.row == 0);
    if (first < 0) return null;
    final geometry = _measure(cells, constraints, dry: true);
    final value =
        geometry.baselines.first ??
        cells[first].getDryBaseline(
          _constraintsFor(geometry, positions[first]),
          baseline,
        );
    return value == null ? null : _outer.top + _verticalSpacing + value;
  }

  @override
  void performLayout() {
    final cells = _cells;
    _baselineDistance = null;
    _borderPainter = null;
    if (cells.isEmpty) {
      _logicalWidth = 0;
      size = constraints.constrain(Size.zero);
      _paintBounds = Offset.zero & size;
      return;
    }
    final positions = _positions(cells);
    final geometry = _measure(cells, constraints, dry: false);
    _logicalWidth = geometry.columnOffsets.last + _spacingWidth;
    final height =
        geometry.rowOffsets.last +
        _verticalSpacing * (geometry.heights.length + 1) +
        _outer.vertical;
    var bounds = Rect.fromLTWH(0, 0, _logicalWidth, height);
    var paintBounds = Rect.zero;
    var firstRowMeasured = false;
    for (var index = 0; index < cells.length; index++) {
      final cell = cells[index];
      final position = positions[index];
      final cellConstraints = _constraintsFor(geometry, position);
      cell.layout(cellConstraints, parentUsesSize: true);
      final offset = _offsetFor(geometry, position, cell.size.width);
      final data = cell.parentData! as _TableParentData;
      data.sourceOrder = index;
      data.offset = offset;
      final scrollBounds = cell is RenderFlowTableCell
          ? cell.scrollBounds
          : Offset.zero & cell.size;
      bounds = bounds.expandToInclude(scrollBounds.shift(offset));
      paintBounds = paintBounds.expandToInclude(cell.paintBounds.shift(offset));
      if (position.row == 0 && !firstRowMeasured) {
        firstRowMeasured = true;
        final value =
            geometry.baselines.first ??
            cell.getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true);
        _baselineDistance = value == null
            ? null
            : _outer.top + _verticalSpacing + value;
      }
    }
    final shift = Offset(-math.min(0.0, bounds.left), 0);
    if (shift.dx > 0) {
      for (final cell in cells) {
        (cell.parentData! as _TableParentData).offset += shift;
      }
      bounds = bounds.shift(shift);
    }
    if (_collapsedLayout != null) {
      final start = _textDirection == TextDirection.rtl
          ? _outer.right
          : _outer.left;
      _borderPainter = FlowTableBorderPainter(
        borders: _collapsedLayout!.borders,
        columns: [for (final x in geometry.columnOffsets) x + start],
        rows: [for (final y in geometry.rowOffsets) y + _outer.top],
        logicalWidth: _logicalWidth,
        rightToLeft: _textDirection == TextDirection.rtl,
        foreground: _foreground,
      );
      _borderShift = shift;
    }
    size = constraints.constrain(Size(bounds.right, height));
    _paintBounds = paintBounds.shift(shift).expandToInclude(Offset.zero & size);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _baselineDistance;
  @override
  Rect get paintBounds => _paintBounds;
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
    _borderPainter?.paint(context.canvas, offset + _borderShift);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!_paintBounds.contains(position) ||
        !hitTestChildren(result, position: position)) {
      return false;
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}

class FlowTableCellBox extends MultiChildRenderObjectWidget {
  FlowTableCellBox({
    super.key,
    required this.style,
    required this.fontSize,
    required this.rootRightToLeft,
    required this.foreground,
    required this.textDirection,
    required this.textAlign,
    this.collapsedBorderInsets,
    required Widget child,
  }) : super(
         children: [
           child,
           if (style.background != null &&
               (!style.hideEmptyDecoration || collapsedBorderInsets != null))
             ReaderBackgroundImage(background: style.background!),
         ],
       );
  final FlowTableCellStyle style;
  final double fontSize;
  final bool rootRightToLeft;
  final Color foreground;
  final TextDirection textDirection;
  final TextAlign textAlign;
  final EdgeInsets? collapsedBorderInsets;
  @override
  RenderFlowTableCell createRenderObject(BuildContext context) =>
      RenderFlowTableCell(
        style: style,
        fontSize: fontSize,
        rootRightToLeft: rootRightToLeft,
        foreground: foreground,
        textDirection: textDirection,
        textAlign: textAlign,
        collapsedBorderInsets: collapsedBorderInsets,
      );
  @override
  void updateRenderObject(
    BuildContext context,
    RenderFlowTableCell renderObject,
  ) => renderObject.update(
    style: style,
    fontSize: fontSize,
    rootRightToLeft: rootRightToLeft,
    foreground: foreground,
    textDirection: textDirection,
    textAlign: textAlign,
    collapsedBorderInsets: collapsedBorderInsets,
  );
}

class RenderFlowTableCell extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TableParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TableParentData> {
  RenderFlowTableCell({
    required this._style,
    required this._fontSize,
    required this._rootRightToLeft,
    required this._foreground,
    required this._textDirection,
    required this._textAlign,
    this._collapsedBorderInsets,
  });
  FlowTableCellStyle _style;
  double _fontSize;
  bool _rootRightToLeft;
  Color _foreground;
  TextDirection _textDirection;
  TextAlign _textAlign;
  EdgeInsets? _collapsedBorderInsets;
  bool get _hideEmpty =>
      _collapsedBorderInsets == null && _style.hideEmptyDecoration;
  Rect _paintBounds = Rect.zero;
  Rect _contentRect = Rect.zero;
  Rect _scrollBounds = Rect.zero;
  BoxDecoration? _borderDecoration;
  BoxPainter? _borderPainter;
  Color? _backgroundColor;
  FlowTableCellVerticalAlignment get verticalAlignment =>
      _style.verticalAlignment;
  Rect get contentRect => _contentRect;
  Rect get scrollBounds => _scrollBounds;
  int? get sourceOrder => parent is RenderFlowTableLayout
      ? (parentData! as _TableParentData).sourceOrder
      : null;
  void update({
    required FlowTableCellStyle style,
    required double fontSize,
    required bool rootRightToLeft,
    required Color foreground,
    required TextDirection textDirection,
    required TextAlign textAlign,
    EdgeInsets? collapsedBorderInsets,
  }) {
    if (_style == style &&
        _fontSize == fontSize &&
        _rootRightToLeft == rootRightToLeft &&
        _foreground == foreground &&
        _textDirection == textDirection &&
        _textAlign == textAlign &&
        _collapsedBorderInsets == collapsedBorderInsets) {
      return;
    }
    _style = style;
    _fontSize = fontSize;
    _rootRightToLeft = rootRightToLeft;
    _foreground = foreground;
    _textDirection = textDirection;
    _textAlign = textAlign;
    _collapsedBorderInsets = collapsedBorderInsets;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TableParentData) {
      child.parentData = _TableParentData();
    }
  }

  Color _color(FlowBoxColor color) =>
      color.argb == null ? _foreground : Color(color.argb!);
  ({EdgeInsets padding, Border border, Color? background}) _metrics(
    double width,
  ) {
    double length(FlowLength? value) =>
        value?.resolve(
          fontSize: _fontSize,
          rootFontSize: _fontSize,
          containingWidth: width,
        ) ??
        0;
    final padding = _style.padding?.resolve(_rootRightToLeft);
    final decoration = _style.decoration?.resolve(_rootRightToLeft);
    BorderSide side(FlowBoxBorderSide? value) {
      final width = value?.visible == true ? length(value!.width) : 0.0;
      return width > 0
          ? BorderSide(width: width, color: _color(value!.color))
          : BorderSide.none;
    }

    return (
      padding: EdgeInsets.fromLTRB(
        length(padding?.left),
        length(padding?.top),
        length(padding?.right),
        length(padding?.bottom),
      ),
      border: flowPatternBorder(
        Border(
          top: side(decoration?.top),
          right: side(decoration?.right),
          bottom: side(decoration?.bottom),
          left: side(decoration?.left),
        ),
        decoration,
      ),
      background: decoration?.backgroundColor == null
          ? null
          : _color(decoration!.backgroundColor!),
    );
  }

  double _reference(BoxConstraints constraints) =>
      constraints is FlowTableCellConstraints
      ? constraints.tableWidth
      : constraints.hasBoundedWidth
      ? constraints.maxWidth
      : 0;
  EdgeInsets _insets(double reference) {
    final metrics = _metrics(reference);
    return metrics.padding +
        (_collapsedBorderInsets ??
            metrics.border.dimensions.resolve(_textDirection));
  }

  BoxConstraints _bodyConstraints(
    BoxConstraints constraints,
    EdgeInsets insets,
  ) {
    final available = constraints.hasBoundedWidth
        ? math.max(0.0, constraints.maxWidth - insets.horizontal)
        : firstChild!.getMaxIntrinsicWidth(double.infinity);
    // 保留最小内容宽度，溢出交给表格滚动范围，不把有效文字裁成零宽。
    final width = math.max(
      available,
      math.max(
        firstChild!.getMinIntrinsicWidth(double.infinity),
        _minimumContentWidth,
      ),
    );
    return BoxConstraints.tightFor(width: width);
  }

  Offset _offset(
    BoxConstraints constraints,
    Size size,
    Size body,
    EdgeInsets insets,
    double? baseline,
  ) {
    final factor = switch (_textAlign) {
      TextAlign.left => 0.0,
      TextAlign.right => 1.0,
      TextAlign.center => .5,
      TextAlign.start ||
      TextAlign.justify => _textDirection == TextDirection.rtl ? 1.0 : 0.0,
      TextAlign.end => _textDirection == TextDirection.rtl ? 0.0 : 1.0,
    };
    final extra = math.max(0.0, size.height - body.height - insets.vertical);
    final y = switch (verticalAlignment) {
      FlowTableCellVerticalAlignment.top => insets.top,
      FlowTableCellVerticalAlignment.middle => insets.top + extra / 2,
      FlowTableCellVerticalAlignment.bottom => insets.top + extra,
      FlowTableCellVerticalAlignment.baseline =>
        constraints is FlowTableCellConstraints &&
                constraints.rowBaseline != null &&
                baseline != null
            ? constraints.rowBaseline! - baseline
            : insets.top,
    };
    return Offset(
      insets.left + (size.width - insets.horizontal - body.width) * factor,
      y,
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      math.max(firstChild!.getMinIntrinsicWidth(height), _minimumContentWidth) +
      _insets(0).horizontal;
  @override
  double computeMaxIntrinsicWidth(double height) =>
      math.max(firstChild!.getMaxIntrinsicWidth(height), _minimumContentWidth) +
      _insets(0).horizontal;

  double get _minimumContentWidth {
    final width = _style.minimumWidth?.resolve(
      fontSize: _fontSize,
      rootFontSize: _fontSize,
      containingWidth: 0,
    );
    return width != null && width.isFinite && width > 0 ? width : 0;
  }

  Size _naturalSize(Size body, EdgeInsets insets) {
    final minimum = _style.minimumHeight?.resolve(
      fontSize: _fontSize,
      rootFontSize: _fontSize,
      containingWidth: 0,
    );
    final height = minimum != null && minimum.isFinite ? minimum : 0.0;
    return Size(
      body.width + insets.horizontal,
      math.max(body.height, height) + insets.vertical,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final insets = _insets(_reference(constraints));
    final body = firstChild!.getDryLayout(
      _bodyConstraints(constraints, insets),
    );
    return constraints.constrain(_naturalSize(body, insets));
  }

  Rect getDryScrollBounds(FlowTableCellConstraints constraints) {
    final insets = _insets(constraints.tableWidth);
    final bodyConstraints = _bodyConstraints(constraints, insets);
    final body = firstChild!.getDryLayout(bodyConstraints);
    final size = constraints.constrain(_naturalSize(body, insets));
    final baseline =
        verticalAlignment == FlowTableCellVerticalAlignment.baseline
        ? firstChild!.getDryBaseline(bodyConstraints, TextBaseline.alphabetic)
        : null;
    final content = _offset(constraints, size, body, insets, baseline) & body;
    return (Offset.zero & size).expandToInclude(content);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeDryLayout(BoxConstraints.tightForFinite(width: width)).height;
  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);
  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final insets = _insets(_reference(constraints));
    final bodyConstraints = _bodyConstraints(constraints, insets);
    final value = firstChild!.getDryBaseline(bodyConstraints, baseline);
    if (value == null) return null;
    final body = firstChild!.getDryLayout(bodyConstraints);
    final size = constraints.constrain(_naturalSize(body, insets));
    return _offset(constraints, size, body, insets, value).dy + value;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final value = firstChild!.getDistanceToActualBaseline(baseline);
    return value == null ? null : _contentRect.top + value;
  }

  @override
  void performLayout() {
    final metrics = _metrics(_reference(constraints));
    final insets =
        metrics.padding +
        (_collapsedBorderInsets ??
            metrics.border.dimensions.resolve(_textDirection));
    final body = firstChild!;
    body.layout(_bodyConstraints(constraints, insets), parentUsesSize: true);
    size = constraints.constrain(_naturalSize(body.size, insets));
    final baseline =
        verticalAlignment == FlowTableCellVerticalAlignment.baseline
        ? body.getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true)
        : null;
    final offset = _offset(constraints, size, body.size, insets, baseline);
    (body.parentData! as _TableParentData).offset = offset;
    _contentRect = offset & body.size;
    _scrollBounds = (Offset.zero & size).expandToInclude(_contentRect);
    _paintBounds = (Offset.zero & size).expandToInclude(
      body.paintBounds.shift(offset),
    );
    final background = childAfter(body);
    if (background != null) {
      final border =
          _collapsedBorderInsets ??
          metrics.border.dimensions.resolve(_textDirection);
      background.layout(
        BoxConstraints.tight(
          Size(
            math.max(0.0, size.width - border.horizontal),
            math.max(0.0, size.height - border.vertical),
          ),
        ),
        parentUsesSize: true,
      );
      (background.parentData! as _TableParentData).offset = Offset(
        border.left,
        border.top,
      );
    }
    _backgroundColor = metrics.background;
    final decoration = BoxDecoration(
      border: _collapsedBorderInsets == null ? metrics.border : null,
    );
    if (_borderDecoration != decoration) {
      _borderPainter?.dispose();
      _borderDecoration = decoration;
      _borderPainter = decoration.createBoxPainter();
    }
  }

  @override
  Rect get paintBounds => _paintBounds;
  @override
  void paint(PaintingContext context, Offset offset) {
    if (_hideEmpty) return;
    if (_backgroundColor != null) {
      context.canvas.drawRect(
        offset & size,
        Paint()..color = _backgroundColor!,
      );
    }
    final body = firstChild!;
    final background = childAfter(body);
    if (background != null) {
      context.paintChild(
        background,
        offset + (background.parentData! as _TableParentData).offset,
      );
    }
    context.paintChild(
      body,
      offset + (body.parentData! as _TableParentData).offset,
    );
    _borderPainter?.paint(
      context.canvas,
      offset,
      ImageConfiguration(size: size, textDirection: _textDirection),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_hideEmpty) return false;
    final body = firstChild!;
    return result.addWithPaintOffset(
      offset: (body.parentData! as _TableParentData).offset,
      position: position,
      hitTest: (result, position) => body.hitTest(result, position: position),
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!_paintBounds.contains(position) ||
        !hitTestChildren(result, position: position)) {
      return false;
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  void dispose() {
    _borderPainter?.dispose();
    super.dispose();
  }
}
