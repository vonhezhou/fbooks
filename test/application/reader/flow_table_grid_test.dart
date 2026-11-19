import 'package:fbooks/application/reader/flow_table_grid.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

FlowTable table(List<List<FlowTableCellSpan>> layout, {List<int>? groups}) {
  final rows = <List<String>>[];
  final metadata = <FlowTableRowLayout>[];
  for (var i = 0; i < layout.length; i++) {
    metadata.add(
      FlowTableRowLayout(
        group: groups?[i] ?? 1,
        sourceIndex: layout[i].isEmpty ? null : rows.length,
        cells: layout[i],
      ),
    );
    if (layout[i].isNotEmpty) {
      rows.add([for (var c = 0; c < layout[i].length; c++) '$i:$c']);
    }
  }
  return FlowTable(rows: rows, rowLayout: metadata);
}

void main() {
  const one = FlowTableCellSpan();
  test(
    'column spans and row spans skip occupied slots without duplicating cells',
    () {
      final source = table([
        [const FlowTableCellSpan(columnSpan: 2, rowSpan: 2), one],
        [one],
        [one, one, one],
      ]);
      final grid = buildFlowTableGrid(source)!;
      expect(grid.rows, 3);
      expect(grid.columns, 3);
      expect(
        grid.cells.map(
          (c) => (
            c.sourceRow,
            c.sourceColumn,
            c.row,
            c.column,
            c.rowSpan,
            c.columnSpan,
          ),
        ),
        [
          (0, 0, 0, 0, 2, 2),
          (0, 1, 0, 2, 1, 1),
          (1, 0, 1, 2, 1, 1),
          (2, 0, 2, 0, 1, 1),
          (2, 1, 2, 1, 1, 1),
          (2, 2, 2, 2, 1, 1),
        ],
      );
      expect(source.rows.map((r) => r.length), [2, 1, 3]);
      expect(() => grid.cells.add(grid.cells.first), throwsUnsupportedError);
    },
  );
  test('zero spans include empty rows and stop at group boundary', () {
    final grid = buildFlowTableGrid(
      table(
        [
          [const FlowTableCellSpan(rowSpan: 0), one],
          [],
          [one],
          [one],
        ],
        groups: [1, 1, 1, 2],
      ),
    )!;
    expect(grid.rows, 4);
    expect(grid.cells.first.rowSpan, 3);
    expect(grid.cells[2].row, 2);
    expect(grid.cells[2].column, 1);
    expect(grid.cells.last.row, 3);
    expect(grid.cells.last.column, 0);
    expect(grid.cells.last.sourceRow, 2);
  });
  test('positive spans clamp to actual rows in their own group', () {
    final grid = buildFlowTableGrid(
      table(
        [
          [const FlowTableCellSpan(rowSpan: 65534)],
          [one],
          [one],
        ],
        groups: [1, 1, 2],
      ),
    )!;
    expect(grid.cells.first.rowSpan, 2);
    expect(grid.cells[1].column, 1);
    expect(grid.cells.last.column, 0);
  });
  test('occupied intervals cover all columns of a spanning cell', () {
    final grid = buildFlowTableGrid(
      table([
        [one, const FlowTableCellSpan(columnSpan: 3, rowSpan: 2)],
        [one, one],
      ]),
    )!;
    expect(grid.cells.last.column, 4);
    expect(grid.columns, 5);
  });
  test('overlap in a malformed table leaves original matrix available', () {
    final source = table([
      [one, const FlowTableCellSpan(rowSpan: 2)],
      [const FlowTableCellSpan(columnSpan: 2)],
    ]);
    final before = source.text;
    expect(buildFlowTableGrid(source), isNull);
    expect(source.text, before);
  });
  test('column budget is checked without allocating every covered slot', () {
    final spans = List.filled(4, const FlowTableCellSpan(columnSpan: 1000));
    expect(
      buildFlowTableGrid(
        table([
          [...spans, const FlowTableCellSpan(columnSpan: 96)],
        ]),
      )!.columns,
      4096,
    );
    expect(
      buildFlowTableGrid(
        table([
          [...spans, const FlowTableCellSpan(columnSpan: 97)],
        ]),
      ),
      isNull,
    );
  });
  test(
    'legacy, incomplete and inconsistent matrices keep dense presentation',
    () {
      expect(
        buildFlowTableGrid(
          const FlowTable(
            rows: [
              ['A'],
            ],
          ),
        ),
        isNull,
      );
      for (final rows in [
        [
          const FlowTableRowLayout(group: 1, sourceIndex: null, cells: [one]),
        ],
        [
          const FlowTableRowLayout(group: 1, sourceIndex: 1, cells: [one]),
        ],
        [const FlowTableRowLayout(group: 1, sourceIndex: 0, cells: [])],
        <FlowTableRowLayout>[],
      ]) {
        expect(
          buildFlowTableGrid(
            FlowTable(
              rows: const [
                ['A'],
              ],
              rowLayout: rows,
            ),
          ),
          isNull,
        );
      }
    },
  );
}
