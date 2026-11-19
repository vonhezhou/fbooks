import 'package:fbooks/application/reader/flow_collapsed_border.dart';
import 'package:fbooks/application/reader/flow_collapsed_border_grid.dart';
import 'package:fbooks/application/reader/flow_table_grid.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

FlowBoxBorderSide side(
  int color, {
  double width = 2,
  FlowBoxBorderStyle style = FlowBoxBorderStyle.solid,
  FlowLengthUnit unit = FlowLengthUnit.pixels,
}) => FlowBoxBorderSide(
  width: FlowLength(width, unit),
  style: style,
  color: FlowBoxColor(color),
);

FlowDirectionalBoxDecoration box({
  FlowBoxBorderSide? top,
  FlowBoxBorderSide? right,
  FlowBoxBorderSide? bottom,
  FlowBoxBorderSide? left,
}) {
  final value = FlowBoxDecoration(
    top: top ?? const FlowBoxBorderSide(),
    right: right ?? const FlowBoxBorderSide(),
    bottom: bottom ?? const FlowBoxBorderSide(),
    left: left ?? const FlowBoxBorderSide(),
  );
  return FlowDirectionalBoxDecoration(leftToRight: value, rightToLeft: value);
}

const one = FlowTableCellSpan();
FlowTable table({
  List<List<FlowTableCellSpan>> spans = const [
    [one, one],
    [one, one],
  ],
  List<List<FlowTableCellStyle>> styles = const [],
  FlowDirectionalBoxDecoration? decoration,
  List<FlowDirectionalBoxDecoration?> rowDecorations = const [],
  List<FlowTableTrackLayout> rowGroups = const [],
  List<FlowTableTrackLayout> columns = const [],
  List<FlowTableTrackLayout> columnGroups = const [],
  int declaredColumns = 0,
  bool? rtl,
  bool collapse = true,
}) => FlowTable(
  rows: [
    for (var r = 0; r < spans.length; r++)
      [for (var c = 0; c < spans[r].length; c++) '$r:$c'],
  ],
  rowLayout: [
    for (var r = 0; r < spans.length; r++)
      FlowTableRowLayout(
        group: 0,
        sourceIndex: r,
        cells: spans[r],
        decoration: r < rowDecorations.length ? rowDecorations[r] : null,
      ),
  ],
  cellStyles: styles,
  collapsedBorders: collapse,
  decoration: decoration,
  rowGroups: rowGroups,
  columnLayout: columns,
  columnGroups: columnGroups,
  declaredColumns: declaredColumns,
  rightToLeft: rtl,
);

FlowCollapsedBorderGrid? resolve(
  FlowTable source, {
  bool rtl = false,
  double font = 16,
  double? rootFont,
  FlowTableGrid? grid,
}) => buildFlowCollapsedBorderGrid(
  source,
  grid:
      grid ??
      buildFlowTableGrid(source, minimumColumns: source.declaredColumns)!,
  fontSize: font,
  rootFontSize: rootFont,
  rootRightToLeft: rtl,
);

List<FlowTableBorderSegment> line(
  FlowCollapsedBorderGrid grid,
  FlowTableBorderAxis axis,
  int index,
) => grid.segments.where((s) => s.axis == axis && s.line == index).toList();

void main() {
  test('a rowspan edge resolves each adjacent row independently', () {
    final source = table(
      spans: const [
        [FlowTableCellSpan(rowSpan: 2), one],
        [one],
      ],
      styles: [
        [
          FlowTableCellStyle(decoration: box(right: side(1, width: 1))),
          FlowTableCellStyle(decoration: box(left: side(2, width: 8))),
        ],
        [FlowTableCellStyle(decoration: box(left: side(3, width: 4)))],
      ],
    );
    final edges = line(resolve(source)!, FlowTableBorderAxis.vertical, 1);
    expect(
      edges.map(
        (s) => (s.start, s.end, s.winner.width, s.winner.side.color.argb),
      ),
      [(0, 1, 8.0, 2), (1, 2, 4.0, 3)],
    );
    expect(source.text, '0:0\t0:1\n1:0');
  });
  test('same-level ties prefer earlier row before earlier column', () {
    final source = table(
      spans: const [
        [one, FlowTableCellSpan(rowSpan: 2)],
        [one],
        [FlowTableCellSpan(columnSpan: 2)],
      ],
      styles: [
        [
          const FlowTableCellStyle(),
          FlowTableCellStyle(decoration: box(bottom: side(1))),
        ],
        [const FlowTableCellStyle()],
        [FlowTableCellStyle(decoration: box(top: side(2)))],
      ],
    );
    final edges = line(resolve(source)!, FlowTableBorderAxis.horizontal, 2);
    expect(edges.map((s) => (s.start, s.end, s.winner.side.color.argb)), [
      (0, 1, 2),
      (1, 2, 1),
    ]);
  });
  for (final rtl in [false, true]) {
    test('equal neighboring cells prefer inline start with rtl=$rtl', () {
      final source = table(
        spans: const [
          [one, one],
        ],
        rtl: rtl,
        styles: [
          [
            FlowTableCellStyle(
              decoration: box(left: side(1), right: side(1)),
            ),
            FlowTableCellStyle(
              decoration: box(left: side(2), right: side(2)),
            ),
          ],
        ],
      );
      expect(
        line(
          resolve(source)!,
          FlowTableBorderAxis.vertical,
          1,
        ).single.winner.side.color.argb,
        1,
      );
    });
    test('physical sides map to logical grid lines with rtl=$rtl', () {
      final source = table(
        spans: const [
          [one],
        ],
        rtl: rtl,
        decoration: box(left: side(1), right: side(2)),
      );
      final grid = resolve(source, rtl: !rtl)!;
      expect(
        line(
          grid,
          FlowTableBorderAxis.vertical,
          0,
        ).single.winner.side.color.argb,
        rtl ? 2 : 1,
      );
      expect(
        line(
          grid,
          FlowTableBorderAxis.vertical,
          1,
        ).single.winner.side.color.argb,
        rtl ? 1 : 2,
      );
    });
  }
  test('root direction selects the projected physical decoration', () {
    final source = table(
      spans: const [
        [one],
      ],
      decoration: FlowDirectionalBoxDecoration(
        leftToRight: FlowBoxDecoration(top: side(1)),
        rightToLeft: FlowBoxDecoration(top: side(2)),
      ),
    );
    expect(resolve(source)!.segments.single.winner.side.color.argb, 1);
    expect(
      resolve(source, rtl: true)!.segments.single.winner.side.color.argb,
      2,
    );
  });
  test('colspan blocks column-owner lines only inside the merged cell', () {
    final source = table(
      spans: const [
        [FlowTableCellSpan(columnSpan: 2)],
        [one, one],
      ],
      columns: [
        FlowTableTrackLayout(
          start: 0,
          span: 1,
          decoration: box(right: side(1)),
        ),
      ],
    );
    final edges = line(resolve(source)!, FlowTableBorderAxis.vertical, 1);
    expect(edges.map((s) => (s.start, s.end)), [(1, 2)]);
  });
  test('rowspan blocks row-owner lines only inside the merged cell', () {
    final source = table(
      spans: const [
        [FlowTableCellSpan(rowSpan: 2), one],
        [one],
      ],
      rowDecorations: [box(bottom: side(1))],
    );
    final edges = line(resolve(source)!, FlowTableBorderAxis.horizontal, 1);
    expect(edges.map((s) => (s.start, s.end)), [(1, 2)]);
  });
  for (final origin in FlowCollapsedBorderOrigin.values) {
    test(
      'all owner levels compete and ${origin.name} outranks lower owners',
      () {
        FlowDirectionalBoxDecoration? decoration(
          FlowCollapsedBorderOrigin owner,
        ) => owner.index <= origin.index ? box(top: side(owner.index)) : null;
        final source = table(
          spans: const [
            [one],
          ],
          decoration: decoration(FlowCollapsedBorderOrigin.table),
          rowDecorations: [decoration(FlowCollapsedBorderOrigin.row)],
          rowGroups: [
            FlowTableTrackLayout(
              start: 0,
              span: 1,
              decoration: decoration(FlowCollapsedBorderOrigin.rowGroup),
            ),
          ],
          columns: [
            FlowTableTrackLayout(
              start: 0,
              span: 1,
              decoration: decoration(FlowCollapsedBorderOrigin.column),
            ),
          ],
          columnGroups: [
            FlowTableTrackLayout(
              start: 0,
              span: 1,
              decoration: decoration(FlowCollapsedBorderOrigin.columnGroup),
            ),
          ],
          styles: [
            [
              FlowTableCellStyle(
                decoration: decoration(FlowCollapsedBorderOrigin.cell),
              ),
            ],
          ],
        );
        expect(resolve(source)!.segments.single.winner.origin, origin);
      },
    );
  }
  test('hidden suppresses wider cells and empty-cells does not suppress candidates', () {
    final source = table(
      spans: const [
        [one],
      ],
      decoration: box(top: side(1, style: FlowBoxBorderStyle.hidden)),
      styles: [
        [
          FlowTableCellStyle(
            hideEmptyDecoration: true,
            decoration: box(top: side(2, width: 10), bottom: side(3)),
          ),
        ],
      ],
    );
    final grid = resolve(source)!;
    final hidden = line(grid, FlowTableBorderAxis.horizontal, 0).single.winner;
    expect(hidden.side.style, FlowBoxBorderStyle.hidden);
    expect(hidden.usedWidth, 0);
    expect(
      line(
        grid,
        FlowTableBorderAxis.horizontal,
        1,
      ).single.winner.side.color.argb,
      3,
    );
  });
  test('relative width resolves once and current color stays deferred', () {
    final source = table(
      spans: const [
        [one],
      ],
      decoration: box(
        top: side(1, width: 2, unit: FlowLengthUnit.em),
        bottom: const FlowBoxBorderSide(
          visible: true,
          width: FlowLength(3, FlowLengthUnit.rootEm),
        ),
      ),
    );
    final grid = resolve(source, font: 10, rootFont: 12)!;
    expect(
      line(grid, FlowTableBorderAxis.horizontal, 0).single.winner.width,
      20,
    );
    final bottom = line(grid, FlowTableBorderAxis.horizontal, 1).single.winner;
    expect(bottom.width, 36);
    expect(bottom.side.color.argb, isNull);
  });
  test(
    'declared unused columns remain compact and border output is immutable',
    () {
      final source = table(
        spans: const [
          [one],
        ],
        declaredColumns: 4096,
        decoration: box(top: side(1)),
      );
      final grid = resolve(source)!;
      expect(grid.columns, 4096);
      expect(grid.segments.single.end, 4096);
      expect(() => grid.segments.clear(), throwsUnsupportedError);
      expect(buildFlowTableGrid(source, minimumColumns: -1), isNull);
      expect(buildFlowTableGrid(source, minimumColumns: 4097), isNull);
      expect(buildFlowTableGrid(source)!.columns, 1);
    },
  );
  test(
    'missing candidates are empty while invalid input preserves fallback',
    () {
      expect(resolve(table())!.segments, isEmpty);
      expect(resolve(table(collapse: false)), isNull);
      for (final width in [-1.0, double.nan, double.infinity]) {
        expect(
          resolve(
            table(
              decoration: box(top: side(1, width: width)),
            ),
          ),
          isNull,
        );
      }
      for (final font in [0.0, -1.0, double.nan, double.infinity]) {
        expect(resolve(table(), font: font), isNull);
        expect(resolve(table(), rootFont: font), isNull);
      }
      expect(
        resolve(
          table(columns: const [FlowTableTrackLayout(start: 1, span: 2)]),
        ),
        isNotNull,
      );
      expect(
        resolve(
          table(rowGroups: const [FlowTableTrackLayout(start: 1, span: 2)]),
        ),
        isNull,
      );
      final source = table(declaredColumns: 3);
      expect(resolve(source, grid: buildFlowTableGrid(source))!.columns, 2);
    },
  );
  test('candidate budget stops expansion without rewriting source cells', () {
    final decoration = box(
      top: side(1),
      right: side(1),
      bottom: side(1),
      left: side(1),
    );
    final source = table(
      spans: List.generate(17000, (_) => [one]),
      styles: List.generate(
        17000,
        (_) => [FlowTableCellStyle(decoration: decoration)],
      ),
    );
    final before = source.text;
    expect(resolve(source), isNull);
    expect(source.text, before);
  });
}
