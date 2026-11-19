import 'dart:math' as math;

import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/features/reader/presentation/reader_background_image.dart';
import 'package:flutter/material.dart';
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
    required super.children,
  }) : assert(columns > 0),
       assert(horizontalSpacing >= 0 && horizontalSpacing < double.infinity),
       assert(verticalSpacing >= 0 && verticalSpacing < double.infinity);
  final int columns;
  final TextDirection textDirection;
  final double horizontalSpacing;
  final double verticalSpacing;
  @override
  RenderFlowTableLayout createRenderObject(BuildContext context) =>
      RenderFlowTableLayout(
        columns: columns,
        textDirection: textDirection,
        horizontalSpacing: horizontalSpacing,
        verticalSpacing: verticalSpacing,
      );
  @override
  void updateRenderObject(
    BuildContext context,
    RenderFlowTableLayout renderObject,
  ) => renderObject.update(
    columns,
    textDirection,
    horizontalSpacing,
    verticalSpacing,
  );
}

class _TableParentData extends ContainerBoxParentData<RenderBox> {
  int sourceOrder = 0;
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
  });
  int _columns;
  TextDirection _textDirection;
  double _horizontalSpacing;
  double _verticalSpacing;
  double get _spacingWidth => (_columns + 1) * _horizontalSpacing;
  double _logicalWidth = 0;
  Rect _paintBounds = Rect.zero;
  double? _baselineDistance;
  double get logicalWidth => _logicalWidth;

  void update(
    int columns,
    TextDirection direction,
    double horizontalSpacing,
    double verticalSpacing,
  ) {
    if (_columns == columns &&
        _textDirection == direction &&
        _horizontalSpacing == horizontalSpacing &&
        _verticalSpacing == verticalSpacing) {
      return;
    }
    _columns = columns;
    _textDirection = direction;
    _horizontalSpacing = horizontalSpacing;
    _verticalSpacing = verticalSpacing;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TableParentData) {
      child.parentData = _TableParentData();
    }
  }

  List<RenderBox> get _cells {
    final result = <RenderBox>[];
    for (
      RenderBox? child = firstChild;
      child != null;
      child = childAfter(child)
    ) {
      result.add(child);
    }
    assert(result.length % _columns == 0);
    return result;
  }

  List<double> _widths(List<RenderBox> cells, {bool minimum = false}) {
    final widths = List<double>.filled(_columns, 0);
    for (var i = 0; i < cells.length; i++) {
      final width = minimum
          ? cells[i].getMinIntrinsicWidth(double.infinity)
          : cells[i].getMaxIntrinsicWidth(double.infinity);
      widths[i % _columns] = math.max(widths[i % _columns], width);
    }
    return widths;
  }

  List<double> _usedWidths(List<RenderBox> cells, BoxConstraints constraints) {
    final widths = _widths(cells);
    final natural = widths.fold(0.0, (a, b) => a + b);
    final used = math.max(
      0.0,
      constraints.constrainWidth(natural + _spacingWidth) - _spacingWidth,
    );
    if (used == natural) return widths;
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

  ({double height, double? baseline}) _dryRow(
    List<RenderBox> cells,
    int row,
    List<double> widths,
    double tableWidth,
  ) {
    var height = 0.0;
    var before = 0.0;
    var after = 0.0;
    var hasBaseline = false;
    for (var col = 0; col < _columns; col++) {
      final cell = cells[row * _columns + col];
      final constraints = FlowTableCellConstraints(
        width: widths[col],
        tableWidth: tableWidth,
      );
      final measured = cell.getDryLayout(constraints);
      height = math.max(height, measured.height);
      if (cell is RenderFlowTableCell &&
          cell.verticalAlignment == FlowTableCellVerticalAlignment.baseline) {
        final baseline = cell.getDryBaseline(
          constraints,
          TextBaseline.alphabetic,
        );
        if (baseline != null) {
          hasBaseline = true;
          before = math.max(before, baseline);
          after = math.max(after, measured.height - baseline);
        }
      }
    }
    return (
      height: math.max(height, before + after),
      baseline: hasBaseline ? before : null,
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final cells = _cells;
    if (cells.isEmpty) return constraints.constrain(Size.zero);
    final widths = _usedWidths(cells, constraints);
    final tableWidth = widths.fold(0.0, (a, b) => a + b) + _spacingWidth;
    var top = _verticalSpacing;
    var bounds = Rect.zero;
    for (var row = 0; row < cells.length ~/ _columns; row++) {
      final measured = _dryRow(cells, row, widths, tableWidth);
      var left = _horizontalSpacing;
      for (var col = 0; col < _columns; col++) {
        final cell = cells[row * _columns + col];
        final cellConstraints = FlowTableCellConstraints(
          width: widths[col],
          tableWidth: tableWidth,
          rowHeight: measured.height,
          rowBaseline: measured.baseline,
        );
        final box = cell is RenderFlowTableCell
            ? cell.getDryScrollBounds(cellConstraints)
            : Offset.zero & cell.getDryLayout(cellConstraints);
        final x = _textDirection == TextDirection.rtl
            ? tableWidth - left - widths[col]
            : left;
        bounds = bounds.expandToInclude(box.shift(Offset(x, top)));
        left += widths[col] + _horizontalSpacing;
      }
      top += measured.height + _verticalSpacing;
    }
    bounds = bounds.expandToInclude(Rect.fromLTWH(0, 0, tableWidth, top));
    return constraints.constrain(
      Size(bounds.right - math.min(0.0, bounds.left), top),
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
    final widths = _usedWidths(cells, constraints);
    final tableWidth = widths.fold(0.0, (a, b) => a + b) + _spacingWidth;
    final row = _dryRow(cells, 0, widths, tableWidth);
    final value =
        row.baseline ??
        cells.first.getDryBaseline(
          FlowTableCellConstraints(
            width: widths.first,
            tableWidth: tableWidth,
            rowHeight: row.height,
          ),
          baseline,
        );
    return value == null ? null : _verticalSpacing + value;
  }

  @override
  void performLayout() {
    final cells = _cells;
    _baselineDistance = null;
    if (cells.isEmpty) {
      _logicalWidth = 0;
      size = constraints.constrain(Size.zero);
      _paintBounds = Offset.zero & size;
      return;
    }
    final widths = _usedWidths(cells, constraints);
    _logicalWidth = widths.fold(0.0, (a, b) => a + b) + _spacingWidth;
    for (var index = 0; index < cells.length; index++) {
      (cells[index].parentData! as _TableParentData).sourceOrder = index;
    }
    var top = _verticalSpacing;
    Rect bounds = Rect.zero;
    Rect paintBounds = Rect.zero;
    for (var row = 0; row < cells.length ~/ _columns; row++) {
      var height = 0.0;
      var before = 0.0;
      var after = 0.0;
      var hasBaseline = false;
      for (var col = 0; col < _columns; col++) {
        final cell = cells[row * _columns + col];
        cell.layout(
          FlowTableCellConstraints(
            width: widths[col],
            tableWidth: _logicalWidth,
          ),
          parentUsesSize: true,
        );
        height = math.max(height, cell.size.height);
        if (cell is RenderFlowTableCell &&
            cell.verticalAlignment == FlowTableCellVerticalAlignment.baseline) {
          final baseline = cell.getDistanceToBaseline(
            TextBaseline.alphabetic,
            onlyReal: true,
          );
          if (baseline != null) {
            hasBaseline = true;
            before = math.max(before, baseline);
            after = math.max(after, cell.size.height - baseline);
          }
        }
      }
      height = math.max(height, before + after);
      var left = _horizontalSpacing;
      for (var col = 0; col < _columns; col++) {
        final cell = cells[row * _columns + col];
        cell.layout(
          FlowTableCellConstraints(
            width: widths[col],
            tableWidth: _logicalWidth,
            rowHeight: height,
            rowBaseline: hasBaseline ? before : null,
          ),
          parentUsesSize: true,
        );
        final offset = Offset(
          _textDirection == TextDirection.rtl
              ? _logicalWidth - left - widths[col]
              : left,
          top,
        );
        (cell.parentData! as _TableParentData).offset = offset;
        final scrollBounds = cell is RenderFlowTableCell
            ? cell.scrollBounds
            : Offset.zero & cell.size;
        bounds = bounds.expandToInclude(scrollBounds.shift(offset));
        paintBounds = paintBounds.expandToInclude(
          cell.paintBounds.shift(offset),
        );
        if (row == 0 && col == 0) {
          final baseline = hasBaseline
              ? before
              : cell.getDistanceToBaseline(
                  TextBaseline.alphabetic,
                  onlyReal: true,
                );
          _baselineDistance = baseline == null ? null : top + baseline;
        }
        left += widths[col] + _horizontalSpacing;
      }
      top += height + _verticalSpacing;
    }
    bounds = bounds.expandToInclude(Rect.fromLTWH(0, 0, _logicalWidth, top));
    final shift = Offset(-math.min(0.0, bounds.left), 0);
    if (shift.dx > 0) {
      for (final cell in cells) {
        final data = cell.parentData! as _TableParentData;
        data.offset += shift;
      }
      bounds = bounds.shift(shift);
    }
    size = constraints.constrain(Size(bounds.right, top));
    _paintBounds = paintBounds.shift(shift).expandToInclude(Offset.zero & size);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _baselineDistance;

  @override
  Rect get paintBounds => _paintBounds;
  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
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
    required Widget child,
  }) : super(
         children: [
           child,
           if (style.background != null)
             ReaderBackgroundImage(background: style.background!),
         ],
       );
  final FlowTableCellStyle style;
  final double fontSize;
  final bool rootRightToLeft;
  final Color foreground;
  final TextDirection textDirection;
  final TextAlign textAlign;
  @override
  RenderFlowTableCell createRenderObject(BuildContext context) =>
      RenderFlowTableCell(
        style: style,
        fontSize: fontSize,
        rootRightToLeft: rootRightToLeft,
        foreground: foreground,
        textDirection: textDirection,
        textAlign: textAlign,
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
  });
  FlowTableCellStyle _style;
  double _fontSize;
  bool _rootRightToLeft;
  Color _foreground;
  TextDirection _textDirection;
  TextAlign _textAlign;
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
  }) {
    if (_style == style &&
        _fontSize == fontSize &&
        _rootRightToLeft == rootRightToLeft &&
        _foreground == foreground &&
        _textDirection == textDirection &&
        _textAlign == textAlign) {
      return;
    }
    _style = style;
    _fontSize = fontSize;
    _rootRightToLeft = rootRightToLeft;
    _foreground = foreground;
    _textDirection = textDirection;
    _textAlign = textAlign;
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
      border: Border(
        top: side(decoration?.top),
        right: side(decoration?.right),
        bottom: side(decoration?.bottom),
        left: side(decoration?.left),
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
    return metrics.padding + metrics.border.dimensions.resolve(_textDirection);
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
      firstChild!.getMinIntrinsicWidth(double.infinity),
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
      firstChild!.getMinIntrinsicWidth(height) + _insets(0).horizontal;
  @override
  double computeMaxIntrinsicWidth(double height) =>
      firstChild!.getMaxIntrinsicWidth(height) + _insets(0).horizontal;
  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final insets = _insets(_reference(constraints));
    final body = firstChild!.getDryLayout(
      _bodyConstraints(constraints, insets),
    );
    return constraints.constrain(
      Size(body.width + insets.horizontal, body.height + insets.vertical),
    );
  }

  Rect getDryScrollBounds(FlowTableCellConstraints constraints) {
    final insets = _insets(constraints.tableWidth);
    final bodyConstraints = _bodyConstraints(constraints, insets);
    final body = firstChild!.getDryLayout(bodyConstraints);
    final size = constraints.constrain(
      Size(body.width + insets.horizontal, body.height + insets.vertical),
    );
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
    final size = constraints.constrain(
      Size(body.width + insets.horizontal, body.height + insets.vertical),
    );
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
        metrics.padding + metrics.border.dimensions.resolve(_textDirection);
    final body = firstChild!;
    body.layout(_bodyConstraints(constraints, insets), parentUsesSize: true);
    size = constraints.constrain(
      Size(
        body.size.width + insets.horizontal,
        body.size.height + insets.vertical,
      ),
    );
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
      final border = metrics.border.dimensions.resolve(_textDirection);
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
    final decoration = BoxDecoration(border: metrics.border);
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
