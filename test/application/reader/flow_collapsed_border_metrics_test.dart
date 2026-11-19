import 'package:fbooks/application/reader/flow_collapsed_border.dart';
import 'package:fbooks/application/reader/flow_collapsed_border_grid.dart';
import 'package:fbooks/application/reader/flow_collapsed_border_metrics.dart';
import 'package:fbooks/application/reader/flow_table_grid.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:flutter_test/flutter_test.dart';

FlowTableBorderSegment edge(
  FlowTableBorderAxis axis,
  int line,
  int start,
  int end,
  double width, {
  bool hidden = false,
}) => FlowTableBorderSegment(
  axis: axis,
  line: line,
  start: start,
  end: end,
  winner: FlowCollapsedBorderCandidate(
    side: FlowBoxBorderSide(
      style: hidden ? FlowBoxBorderStyle.hidden : FlowBoxBorderStyle.solid,
    ),
    width: width,
    origin: FlowCollapsedBorderOrigin.cell,
  ),
);

const h = FlowTableBorderAxis.horizontal;
const v = FlowTableBorderAxis.vertical;
const grid = FlowTableGrid(
  rows: 2,
  columns: 2,
  cells: [
    FlowTableCellPlacement(
      sourceRow: 0,
      sourceColumn: 0,
      row: 0,
      column: 0,
      rowSpan: 2,
    ),
    FlowTableCellPlacement(sourceRow: 0, sourceColumn: 1, row: 0, column: 1),
    FlowTableCellPlacement(sourceRow: 1, sourceColumn: 0, row: 1, column: 1),
  ],
);

FlowCollapsedBorderMetrics? resolve(
  List<FlowTableBorderSegment> edges, {
  FlowTableGrid cells = grid,
  int rows = 2,
  int columns = 2,
}) => buildFlowCollapsedBorderMetrics(
  cells,
  FlowCollapsedBorderGrid(rows: rows, columns: columns, segments: edges),
);

(double, double, double, double) values(FlowTableBorderInsets insets) =>
    (insets.top, insets.inlineEnd, insets.bottom, insets.inlineStart);

void main() {
  test('merged cell takes maximum half-width along each actual side', () {
    final metrics = resolve([
      edge(h, 0, 0, 1, 6),
      edge(h, 0, 1, 2, 2),
      edge(h, 1, 1, 2, 10),
      edge(h, 2, 0, 2, 4),
      edge(v, 0, 0, 2, 2),
      edge(v, 1, 0, 1, 8),
      edge(v, 1, 1, 2, 4),
      edge(v, 2, 0, 2, 6),
    ])!;
    expect(metrics.cells.map(values), [
      (3.0, 4.0, 2.0, 1.0),
      (1.0, 3.0, 5.0, 4.0),
      (5.0, 3.0, 2.0, 2.0),
    ]);
    expect(values(metrics.tableInsets), (3.0, 3.0, 2.0, 1.0));
  });
  test(
    'later wider outer sides determine table metrics as in the browser sample',
    () {
      final metrics = resolve([
        edge(v, 0, 0, 1, 2),
        edge(v, 0, 1, 2, 20),
        edge(v, 2, 0, 1, 6),
        edge(v, 2, 1, 2, 10),
      ])!;
      expect(values(metrics.tableInsets), (0.0, 5.0, 0.0, 10.0));
      expect(metrics.cells.first.inlineStart, 10);
    },
  );
  test('top and bottom outer metrics consider every column', () {
    final metrics = resolve([
      edge(h, 0, 0, 1, 2),
      edge(h, 0, 1, 2, 12),
      edge(h, 2, 0, 1, 20),
      edge(h, 2, 1, 2, 4),
    ])!;
    expect(values(metrics.tableInsets), (6.0, 0.0, 10.0, 0.0));
  });
  test('hidden and missing sides use zero while fractional widths retain precision', () {
    final metrics = resolve([
      edge(v, 1, 0, 1, 100, hidden: true),
      edge(v, 1, 1, 2, 3),
    ])!;
    expect(metrics.cells.first.inlineEnd, 1.5);
    expect(values(metrics.cells[1]), (0.0, 0.0, 0.0, 0.0));
    expect(metrics.cells[2].inlineStart, 1.5);
  });
  test(
    'range queries skip earlier segments and exclude touching endpoints',
    () {
      final metrics = resolve([
        edge(v, 2, 1, 2, 10),
        edge(v, 2, 0, 1, 2),
        edge(h, 0, 1, 2, 8),
        edge(h, 0, 0, 1, 4),
      ])!;
      expect(metrics.cells[1].inlineEnd, 1);
      expect(metrics.cells[2].inlineEnd, 5);
      expect(metrics.cells.first.top, 2);
      expect(metrics.cells[1].top, 4);
    },
  );
  test('no edges preserves source-order cell count and immutable output', () {
    final metrics = resolve([])!;
    expect(metrics.cells, hasLength(3));
    expect(metrics.cells.map(values), everyElement((0.0, 0.0, 0.0, 0.0)));
    expect(() => metrics.cells.clear(), throwsUnsupportedError);
  });
  test('column span queries one side without allocating covered slots', () {
    const wide = FlowTableGrid(
      rows: 1,
      columns: 4096,
      cells: [
        FlowTableCellPlacement(
          sourceRow: 0,
          sourceColumn: 0,
          row: 0,
          column: 0,
          columnSpan: 4096,
        ),
      ],
    );
    final metrics = resolve(
      [edge(h, 0, 0, 4096, 5)],
      cells: wide,
      rows: 1,
      columns: 4096,
    )!;
    expect(metrics.cells, hasLength(1));
    expect(metrics.cells.single.top, 2.5);
  });
  test(
    'mismatched dimensions and malformed segments leave fallback available',
    () {
      expect(resolve([], rows: 1), isNull);
      expect(resolve([], columns: 3), isNull);
      for (final segment in [
        edge(h, -1, 0, 1, 2),
        edge(v, 3, 0, 1, 2),
        edge(h, 1, -1, 1, 2),
        edge(h, 1, 1, 1, 2),
        edge(h, 1, 0, 3, 2),
      ]) {
        expect(resolve([segment]), isNull);
      }
      expect(resolve([edge(h, 0, 0, 2, 2), edge(h, 0, 1, 2, 4)]), isNull);
      expect(resolve(List.filled(65537, edge(h, 0, 0, 1, 2))), isNull);
    },
  );
  test('invalid cell extents and cell-query budget are checked', () {
    for (final cell in [
      const FlowTableCellPlacement(
        sourceRow: 0,
        sourceColumn: 0,
        row: -1,
        column: 0,
      ),
      const FlowTableCellPlacement(
        sourceRow: 0,
        sourceColumn: 0,
        row: 0,
        column: 2,
      ),
      const FlowTableCellPlacement(
        sourceRow: 0,
        sourceColumn: 0,
        row: 0,
        column: 0,
        rowSpan: 0,
      ),
    ]) {
      expect(
        resolve([], cells: FlowTableGrid(rows: 2, columns: 2, cells: [cell])),
        isNull,
      );
    }
    // Public boundary also rejects adversarial overlapping inputs within a work budget.
    final cells = FlowTableGrid(
      rows: 2,
      columns: 2,
      cells: List.filled(210000, grid.cells.first),
    );
    expect(
      resolve([
        edge(h, 0, 0, 2, 2),
        edge(h, 2, 0, 2, 2),
        edge(v, 0, 0, 2, 2),
        edge(v, 1, 0, 2, 2),
      ], cells: cells),
      isNull,
    );
  });
}
