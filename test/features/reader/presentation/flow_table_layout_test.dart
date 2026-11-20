import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/application/reader/flow_table_grid.dart';
import 'package:fbooks/features/reader/presentation/flow_table_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

FlowDirectionalBoxInsets padding(FlowBoxInsets box) =>
    FlowDirectionalBoxInsets(leftToRight: box, rightToLeft: box);

Widget cell({
  Key? key,
  FlowTableCellStyle style = const FlowTableCellStyle(),
  TextDirection direction = TextDirection.ltr,
  TextAlign align = TextAlign.start,
  EdgeInsets? collapsedBorderInsets,
  Widget child = const SizedBox(width: 40, height: 20),
}) => FlowTableCellBox(
  key: key,
  style: style,
  collapsedBorderInsets: collapsedBorderInsets,
  fontSize: 10,
  rootRightToLeft: direction == TextDirection.rtl,
  foreground: Colors.black,
  textDirection: direction,
  textAlign: align,
  child: child,
);

Future<void> pumpTable(
  WidgetTester tester,
  List<Widget> cells, {
  int columns = 2,
  TextDirection direction = TextDirection.ltr,
  double horizontalSpacing = 0,
  double verticalSpacing = 0,
  FlowTableGrid? grid,
  List<double> rowMinimumHeights = const [],
  List<double> columnMinimumWidths = const [],
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: FlowTableLayout(
              key: const Key('table'),
              columns: grid?.columns ?? columns,
              grid: grid,
              rowMinimumHeights: rowMinimumHeights,
              columnMinimumWidths: columnMinimumWidths,
              textDirection: direction,
              horizontalSpacing: horizontalSpacing,
              verticalSpacing: verticalSpacing,
              children: cells,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'column minima update logical widths, RTL placement and horizontal overflow',
    (tester) async {
      for (final direction in TextDirection.values) {
        Future<void> pump(List<double> widths) => pumpTable(
          tester,
          [
            cell(key: const Key('column-first')),
            cell(key: const Key('column-last')),
          ],
          direction: direction,
          columnMinimumWidths: widths,
        );
        await pump([100, 200]);
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        expect(table.logicalWidth, 300);
        expect(
          tester.getSize(find.byKey(const Key('column-first'))).width,
          100,
        );
        final first = tester
            .getTopLeft(find.byKey(const Key('column-first')))
            .dx;
        final last = tester.getTopLeft(find.byKey(const Key('column-last'))).dx;
        expect(last - first, direction == TextDirection.ltr ? 100 : -200);
        await pump([150, 200]);
        expect(table.logicalWidth, 350);
        expect(
          tester.getSize(find.byKey(const Key('column-first'))).width,
          150,
        );
        await pump([500, 600]);
        expect(table.logicalWidth, 1100);
        expect(
          tester
              .state<ScrollableState>(find.byType(Scrollable))
              .position
              .maxScrollExtent,
          greaterThan(0),
        );
        expect(table.getDryLayout(table.constraints), table.size);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'constrained columns shrink above their minima and preserve overflow below them',
    (tester) async {
      Future<void> pump(double width) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: FlowTableLayout(
                  key: const Key('bounded-table'),
                  columns: 2,
                  textDirection: TextDirection.ltr,
                  columnMinimumWidths: const [60, 90],
                  children: [
                    cell(
                      key: const Key('bounded-first'),
                      child: const Text(
                        'Alpha Beta Gamma',
                        style: TextStyle(fontSize: 10, height: 1),
                      ),
                    ),
                    cell(
                      key: const Key('bounded-last'),
                      child: const Text(
                        'Delta Epsilon Zeta',
                        style: TextStyle(fontSize: 10, height: 1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump(180);
      final table = tester.renderObject<RenderFlowTableLayout>(
        find.byKey(const Key('bounded-table')),
      );
      expect(table.logicalWidth, closeTo(180, .001));
      expect(
        tester.getSize(find.byKey(const Key('bounded-first'))).width,
        greaterThanOrEqualTo(60),
      );
      expect(
        tester.getSize(find.byKey(const Key('bounded-last'))).width,
        greaterThanOrEqualTo(90),
      );
      await pump(120);
      expect(table.logicalWidth, closeTo(150, .001));
      expect(
        tester.getSize(find.byKey(const Key('bounded-first'))).width,
        closeTo(60, .001),
      );
      expect(
        tester.getSize(find.byKey(const Key('bounded-last'))).width,
        closeTo(90, .001),
      );
      expect(table.getDryLayout(table.constraints), table.size);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cell minimum content width adds padding and resolved borders and updates',
    (tester) async {
      const side = FlowBoxBorderSide(width: FlowLength(2), visible: true);
      const borders = FlowBoxDecoration(
        top: side,
        right: side,
        bottom: side,
        left: side,
      );
      const decoration = FlowDirectionalBoxDecoration(
        leftToRight: borders,
        rightToLeft: borders,
      );
      const insets = FlowBoxInsets(
        top: FlowLength(10),
        right: FlowLength(10),
        bottom: FlowLength(10),
        left: FlowLength(10),
      );
      for (final collapsed in [false, true]) {
        for (final width in [80.0, 100.0]) {
          await pumpTable(tester, [
            cell(
              key: const Key('width-cell'),
              style: FlowTableCellStyle(
                minimumWidth: FlowLength(width),
                padding: padding(insets),
                decoration: decoration,
              ),
              collapsedBorderInsets: collapsed ? const EdgeInsets.all(1) : null,
            ),
            cell(
              key: const Key('width-content'),
              style: const FlowTableCellStyle(minimumWidth: FlowLength(1)),
            ),
          ]);
          final first = tester.renderObject<RenderFlowTableCell>(
            find.byKey(const Key('width-cell')),
          );
          expect(first.size.width, width + (collapsed ? 22 : 24));
          expect(first.contentRect.width, width);
          expect(
            tester.getSize(find.byKey(const Key('width-content'))).width,
            40,
          );
          final table = tester.renderObject<RenderFlowTableLayout>(
            find.byKey(const Key('table')),
          );
          expect(table.getDryLayout(table.constraints), table.size);
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'spanning cell width survives tight columns and RTL with no column hints',
    (tester) async {
      const grid = FlowTableGrid(
        rows: 2,
        columns: 2,
        cells: [
          FlowTableCellPlacement(
            sourceRow: 0,
            sourceColumn: 0,
            row: 0,
            column: 0,
            columnSpan: 2,
          ),
          FlowTableCellPlacement(
            sourceRow: 1,
            sourceColumn: 0,
            row: 1,
            column: 0,
          ),
          FlowTableCellPlacement(
            sourceRow: 1,
            sourceColumn: 1,
            row: 1,
            column: 1,
          ),
        ],
      );
      for (final direction in TextDirection.values) {
        for (final (width, expectedTableWidth) in [
          (200.0, 216.0),
          (100.0, 160.0),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 160,
                  child: FlowTableLayout(
                    key: const Key('spanned-width-table'),
                    columns: 2,
                    grid: grid,
                    horizontalSpacing: 6,
                    textDirection: direction,
                    children: [
                      cell(
                        key: const Key('width-span'),
                        style: FlowTableCellStyle(
                          minimumWidth: FlowLength(width),
                          padding: padding(
                            const FlowBoxInsets(
                              left: FlowLength(2),
                              right: FlowLength(2),
                            ),
                          ),
                        ),
                      ),
                      cell(key: const Key('width-start')),
                      cell(key: const Key('width-end')),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final table = tester.renderObject<RenderFlowTableLayout>(
            find.byKey(const Key('spanned-width-table')),
          );
          // 内容下限不足时溢出，否则满足父级 160px；跨格不含两侧外部间距。
          expect(table.logicalWidth, closeTo(expectedTableWidth, .001));
          expect(
            tester.getSize(find.byKey(const Key('width-span'))).width,
            closeTo(expectedTableWidth - 12, .001),
          );
          final start = tester
              .getTopLeft(find.byKey(const Key('width-start')))
              .dx;
          final end = tester.getTopLeft(find.byKey(const Key('width-end'))).dx;
          expect(
            direction == TextDirection.ltr ? end - start : start - end,
            closeTo((expectedTableWidth - 18) / 2 + 6, .001),
          );
          expect(table.getDryLayout(table.constraints), table.size);
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'cell minimum content height adds padding and actual borders without clipping',
    (tester) async {
      const side = FlowBoxBorderSide(width: FlowLength(2), visible: true);
      const borders = FlowBoxDecoration(
        top: side,
        right: side,
        bottom: side,
        left: side,
      );
      const decoration = FlowDirectionalBoxDecoration(
        leftToRight: borders,
        rightToLeft: borders,
      );
      const insets = FlowBoxInsets(
        top: FlowLength(10),
        right: FlowLength(10),
        bottom: FlowLength(10),
        left: FlowLength(10),
      );
      for (final collapsed in [false, true]) {
        final resolved = collapsed ? const EdgeInsets.all(1) : null;
        await pumpTable(tester, [
          cell(
            key: const Key('height-cell'),
            style: FlowTableCellStyle(
              minimumHeight: const FlowLength(80),
              padding: padding(insets),
              decoration: decoration,
            ),
            collapsedBorderInsets: resolved,
          ),
          cell(
            key: const Key('content-cell'),
            style: FlowTableCellStyle(
              minimumHeight: const FlowLength(1),
              padding: padding(insets),
              decoration: decoration,
            ),
            collapsedBorderInsets: resolved,
          ),
        ], columns: 1);
        final first = tester.renderObject<RenderFlowTableCell>(
          find.byKey(const Key('height-cell')),
        );
        final last = tester.renderObject<RenderFlowTableCell>(
          find.byKey(const Key('content-cell')),
        );
        expect(first.size.height, collapsed ? 102 : 104);
        expect(last.size.height, collapsed ? 42 : 44);
        expect(first.contentRect.top, collapsed ? 41 : 42);
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        expect(table.getDryLayout(table.constraints), table.size);
        expect(tester.takeException(), isNull);
      }
    },
  );
  testWidgets(
    'row minimum heights retain content and update dry and live geometry',
    (tester) async {
      Future<void> pump(double height) => pumpTable(
        tester,
        [
          cell(
            key: const Key('first-cell'),
            child: const SizedBox(
              key: Key('first-content'),
              width: 40,
              height: 20,
            ),
          ),
          cell(),
          cell(key: const Key('last-cell')),
          cell(),
        ],
        rowMinimumHeights: [height, 10],
      );
      await pump(80);
      expect(tester.getSize(find.byKey(const Key('first-cell'))).height, 80);
      expect(tester.getSize(find.byKey(const Key('last-cell'))).height, 20);
      expect(
        tester.getTopLeft(find.byKey(const Key('first-content'))).dy -
            tester.getTopLeft(find.byKey(const Key('first-cell'))).dy,
        30,
      );
      final render = tester.renderObject<RenderFlowTableLayout>(
        find.byKey(const Key('table')),
      );
      expect(render.getDryLayout(render.constraints), render.size);
      await pump(100);
      expect(tester.getSize(find.byKey(const Key('first-cell'))).height, 100);
      expect(render.getDryLayout(render.constraints), render.size);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('empty layout row minima survive spanning content growth', (
    tester,
  ) async {
    const grid = FlowTableGrid(
      rows: 3,
      columns: 2,
      cells: [
        FlowTableCellPlacement(
          sourceRow: 0,
          sourceColumn: 0,
          row: 0,
          column: 0,
          rowSpan: 3,
        ),
        FlowTableCellPlacement(
          sourceRow: 0,
          sourceColumn: 1,
          row: 0,
          column: 1,
        ),
        FlowTableCellPlacement(
          sourceRow: 1,
          sourceColumn: 0,
          row: 2,
          column: 1,
        ),
      ],
    );
    await pumpTable(
      tester,
      [
        cell(
          key: const Key('spanning'),
          child: const SizedBox(width: 40, height: 200),
        ),
        cell(key: const Key('start')),
        cell(key: const Key('end')),
      ],
      grid: grid,
      rowMinimumHeights: [80, 40, 20],
      verticalSpacing: 2,
    );
    expect(tester.getSize(find.byKey(const Key('spanning'))).height, 200);
    expect(
      tester.getSize(find.byKey(const Key('start'))).height,
      greaterThanOrEqualTo(80),
    );
    expect(
      tester.getSize(find.byKey(const Key('end'))).height,
      greaterThanOrEqualTo(20),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('end'))).dy -
          tester.getTopLeft(find.byKey(const Key('start'))).dy,
      greaterThanOrEqualTo(124),
    );
    final render = tester.renderObject<RenderFlowTableLayout>(
      find.byKey(const Key('table')),
    );
    expect(render.getDryLayout(render.constraints), render.size);
    expect(tester.takeException(), isNull);
  });

  for (final direction in TextDirection.values) {
    const mergedGrid = FlowTableGrid(
      rows: 2,
      columns: 3,
      cells: [
        FlowTableCellPlacement(
          sourceRow: 0,
          sourceColumn: 0,
          row: 0,
          column: 0,
          rowSpan: 2,
          columnSpan: 2,
        ),
        FlowTableCellPlacement(
          sourceRow: 0,
          sourceColumn: 1,
          row: 0,
          column: 2,
        ),
        FlowTableCellPlacement(
          sourceRow: 1,
          sourceColumn: 0,
          row: 1,
          column: 2,
        ),
      ],
    );
    testWidgets(
      'spanning baseline aligns first row in dry and live layout direction=$direction',
      (tester) async {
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
            FlowTableCellPlacement(
              sourceRow: 0,
              sourceColumn: 1,
              row: 0,
              column: 1,
            ),
            FlowTableCellPlacement(
              sourceRow: 1,
              sourceColumn: 0,
              row: 1,
              column: 1,
            ),
          ],
        );
        await pumpTable(
          tester,
          [
            cell(
              style: FlowTableCellStyle(
                verticalAlignment: FlowTableCellVerticalAlignment.baseline,
                padding: padding(const FlowBoxInsets(top: FlowLength(3))),
              ),
              child: const Text('Alpha', style: TextStyle(fontSize: 24)),
            ),
            cell(
              style: FlowTableCellStyle(
                verticalAlignment: FlowTableCellVerticalAlignment.baseline,
                padding: padding(const FlowBoxInsets(top: FlowLength(5))),
              ),
              child: const Text('Beta', style: TextStyle(fontSize: 12)),
            ),
            cell(child: const Text('Gamma', style: TextStyle(fontSize: 12))),
          ],
          direction: direction,
          grid: grid,
          horizontalSpacing: 4,
          verticalSpacing: 6,
        );
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        double baseline(String text) {
          final box = tester.renderObject<RenderBox>(find.text(text));
          return box
              .localToGlobal(
                Offset(
                  0,
                  box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!,
                ),
              )
              .dy;
        }

        expect(baseline('Alpha'), closeTo(baseline('Beta'), .001));
        expect(
          table.getDryBaseline(table.constraints, TextBaseline.alphabetic),
          closeTo(
            baseline('Alpha') - table.localToGlobal(Offset.zero).dy,
            .001,
          ),
        );
        expect(table.getDryLayout(table.constraints), table.size);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'merged cells include internal gaps, row heights and hit regions direction=$direction',
      (tester) async {
        var tapped = false;
        await pumpTable(
          tester,
          [
            cell(
              key: const Key('merged'),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => tapped = true,
                child: const SizedBox(width: 100, height: 80),
              ),
            ),
            cell(
              key: const Key('side'),
              child: const SizedBox(width: 40, height: 20),
            ),
            cell(child: const SizedBox(width: 40, height: 30)),
          ],
          direction: direction,
          grid: mergedGrid,
          horizontalSpacing: 5,
          verticalSpacing: 7,
        );
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        final merged = tester.renderObject<RenderFlowTableCell>(
          find.byKey(const Key('merged')),
        );
        expect(table.size, const Size(155, 94));
        expect(merged.size, const Size(100, 80));
        expect(
          tester.getSize(find.byKey(const Key('side'))),
          const Size(40, 31.5),
        );
        expect(
          merged.localToGlobal(Offset.zero) - table.localToGlobal(Offset.zero),
          Offset(direction == TextDirection.ltr ? 5 : 50, 7),
        );
        expect(table.getDryLayout(table.constraints), table.size);
        await tester.tapAt(merged.localToGlobal(const Offset(20, 40)));
        expect(tapped, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'merged percentage padding references whole table direction=$direction',
      (tester) async {
        await pumpTable(
          tester,
          [
            cell(
              key: const Key('merged-percent'),
              style: FlowTableCellStyle(
                padding: padding(
                  const FlowBoxInsets(
                    top: FlowLength(10, FlowLengthUnit.percent),
                  ),
                ),
              ),
              child: const SizedBox(width: 100, height: 80),
            ),
            cell(),
            cell(),
          ],
          direction: direction,
          grid: mergedGrid,
          horizontalSpacing: 5,
          verticalSpacing: 7,
        );
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        final merged = tester.renderObject<RenderFlowTableCell>(
          find.byKey(const Key('merged-percent')),
        );
        expect(table.logicalWidth, 155);
        expect(merged.contentRect.top, 15.5);
        expect(merged.size.height, 95.5);
        expect(table.getDryLayout(table.constraints), table.size);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'spanning cell gives empty layout rows height without filler cells direction=$direction',
      (tester) async {
        await pumpTable(
          tester,
          [cell(child: const SizedBox(width: 40, height: 40))],
          direction: direction,
          grid: const FlowTableGrid(
            rows: 3,
            columns: 1,
            cells: [
              FlowTableCellPlacement(
                sourceRow: 0,
                sourceColumn: 0,
                row: 0,
                column: 0,
                rowSpan: 3,
              ),
            ],
          ),
          horizontalSpacing: 4,
          verticalSpacing: 5,
        );
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        expect(table.size, const Size(48, 50));
        expect(find.byType(FlowTableCellBox), findsOneWidget);
        expect(table.getDryLayout(table.constraints), table.size);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'spacing includes outer gaps, dry size and percentage reference direction=$direction',
      (tester) async {
        await pumpTable(
          tester,
          [
            cell(
              key: const Key('first'),
              style: FlowTableCellStyle(
                padding: padding(
                  const FlowBoxInsets(
                    top: FlowLength(10, FlowLengthUnit.percent),
                  ),
                ),
              ),
            ),
            cell(),
            cell(),
            cell(),
          ],
          direction: direction,
          horizontalSpacing: 10,
          verticalSpacing: 6,
        );
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        final first = tester.renderObject<RenderFlowTableCell>(
          find.byKey(const Key('first')),
        );
        expect(table.logicalWidth, 110);
        expect(table.size, const Size(110, 69));
        expect(table.getMinIntrinsicWidth(double.infinity), 110);
        expect(table.getMaxIntrinsicWidth(double.infinity), 110);
        expect(table.getDryLayout(table.constraints), table.size);
        expect(first.contentRect.top, 11);
        expect(
          first.localToGlobal(Offset.zero) - table.localToGlobal(Offset.zero),
          Offset(direction == TextDirection.ltr ? 10 : 60, 6),
        );
        await pumpTable(
          tester,
          [cell(), cell(), cell(), cell()],
          direction: direction,
          horizontalSpacing: 0,
          verticalSpacing: 0,
        );
        expect(table.logicalWidth, 80);
        expect(table.size, const Size(80, 40));
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'row baseline and dry baseline include outer spacing direction=$direction',
      (tester) async {
        await pumpTable(
          tester,
          [
            cell(
              key: const Key('baseline-cell'),
              style: const FlowTableCellStyle(
                verticalAlignment: FlowTableCellVerticalAlignment.baseline,
              ),
              child: const Text('Alpha', style: TextStyle(fontSize: 12)),
            ),
            cell(
              style: const FlowTableCellStyle(
                verticalAlignment: FlowTableCellVerticalAlignment.baseline,
              ),
              child: const Text('Beta', style: TextStyle(fontSize: 24)),
            ),
          ],
          direction: direction,
          horizontalSpacing: 8,
          verticalSpacing: 9,
        );
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        final first = tester.renderObject<RenderFlowTableCell>(
          find.byKey(const Key('baseline-cell')),
        );
        final baseline = first.getDryBaseline(
          first.constraints,
          TextBaseline.alphabetic,
        )!;
        expect(
          table.getDryBaseline(table.constraints, TextBaseline.alphabetic),
          baseline + 9,
        );
        expect(table.getDryLayout(table.constraints), table.size);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'cyclic percentage padding uses final table width and dry geometry direction=$direction',
      (tester) async {
        final style = FlowTableCellStyle(
          padding: padding(
            const FlowBoxInsets(
              left: FlowLength(10, FlowLengthUnit.percent),
              top: FlowLength(5, FlowLengthUnit.percent),
              bottom: FlowLength(5, FlowLengthUnit.percent),
            ),
          ),
        );
        await pumpTable(tester, [
          cell(key: const Key('percent'), style: style, direction: direction),
          cell(),
        ], direction: direction);
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        final first = tester.renderObject<RenderFlowTableCell>(
          find.byKey(const Key('percent')),
        );
        expect(table.logicalWidth, 80);
        expect(table.getMaxIntrinsicWidth(double.infinity), 80);
        expect(first.size, const Size(40, 28));
        expect(first.contentRect.top, 4);
        expect(first.contentRect.left, direction == TextDirection.ltr ? 8 : 0);
        expect(table.getDryLayout(table.constraints), table.size);
        expect(first.getDryLayout(first.constraints), first.size);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'reference width invalidates same column constraints direction=$direction',
      (tester) async {
        final style = FlowTableCellStyle(
          padding: padding(
            const FlowBoxInsets(top: FlowLength(10, FlowLengthUnit.percent)),
          ),
        );
        final first = cell(
          key: const Key('same-column'),
          style: style,
          direction: direction,
        );
        await pumpTable(tester, [first, cell()], direction: direction);
        final box = tester.renderObject<RenderFlowTableCell>(
          find.byKey(const Key('same-column')),
        );
        expect(box.contentRect.top, 8);
        await pumpTable(tester, [
          first,
          cell(child: const SizedBox(width: 80, height: 20)),
        ], direction: direction);
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        expect(
          identical(
            box,
            tester.renderObject(find.byKey(const Key('same-column'))),
          ),
          isTrue,
        );
        expect(table.logicalWidth, 120);
        expect(box.size.width, 40);
        expect(box.contentRect.top, 12);
        expect(table.getDryLayout(table.constraints), table.size);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'overconstrained cell content remains scrollable and hittable direction=$direction',
      (tester) async {
        var taps = 0;
        final style = FlowTableCellStyle(
          padding: padding(
            const FlowBoxInsets(right: FlowLength(250, FlowLengthUnit.percent)),
          ),
        );
        await pumpTable(
          tester,
          [
            cell(
              key: const Key('overflow'),
              style: style,
              direction: direction,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox(width: 40, height: 20),
              ),
            ),
          ],
          columns: 1,
          direction: direction,
        );
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        final box = tester.renderObject<RenderFlowTableCell>(
          find.byKey(const Key('overflow')),
        );
        expect(table.logicalWidth, 40);
        final expectedWidth = direction == TextDirection.rtl ? 140.0 : 40.0;
        expect(table.size.width, expectedWidth);
        expect(table.getDryLayout(table.constraints), table.size);
        final point = box.localToGlobal(box.contentRect.center);
        await tester.tapAt(point);
        expect(taps, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final alignment in [
    FlowTableCellVerticalAlignment.top,
    FlowTableCellVerticalAlignment.middle,
    FlowTableCellVerticalAlignment.bottom,
  ]) {
    testWidgets(
      'row fills cell background while positioning content $alignment',
      (tester) async {
        await pumpTable(tester, [
          cell(
            key: const Key('short'),
            style: FlowTableCellStyle(verticalAlignment: alignment),
          ),
          cell(child: const SizedBox(width: 40, height: 60)),
        ]);
        final table = tester.renderObject<RenderFlowTableLayout>(
          find.byKey(const Key('table')),
        );
        final short = tester.renderObject<RenderFlowTableCell>(
          find.byKey(const Key('short')),
        );
        expect(short.size.height, 60);
        expect(short.contentRect.top, switch (alignment) {
          FlowTableCellVerticalAlignment.top => 0,
          FlowTableCellVerticalAlignment.middle => 20,
          FlowTableCellVerticalAlignment.bottom => 40,
          _ => throw StateError('unreachable'),
        });
        expect(table.getDryLayout(table.constraints), table.size);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('baseline cells use one row baseline in dry and live layout', (
    tester,
  ) async {
    const style = FlowTableCellStyle(
      verticalAlignment: FlowTableCellVerticalAlignment.baseline,
    );
    await pumpTable(tester, [
      cell(
        key: const Key('small'),
        style: const FlowTableCellStyle(
          verticalAlignment: FlowTableCellVerticalAlignment.baseline,
          minimumHeight: FlowLength(80),
        ),
        child: const Text('Alpha', style: TextStyle(fontSize: 10, height: 1)),
      ),
      cell(
        key: const Key('large'),
        style: style,
        child: const Text('Beta', style: TextStyle(fontSize: 30, height: 1)),
      ),
    ]);
    final table = tester.renderObject<RenderFlowTableLayout>(
      find.byKey(const Key('table')),
    );
    final small = tester.renderObject<RenderFlowTableCell>(
      find.byKey(const Key('small')),
    );
    final large = tester.renderObject<RenderFlowTableCell>(
      find.byKey(const Key('large')),
    );
    expect(
      small.getDryBaseline(small.constraints, TextBaseline.alphabetic),
      large.getDryBaseline(large.constraints, TextBaseline.alphabetic),
    );
    expect(
      table.getDryBaseline(table.constraints, TextBaseline.alphabetic),
      small.getDryBaseline(small.constraints, TextBaseline.alphabetic),
    );
    expect(small.contentRect.top, greaterThan(large.contentRect.top));
    expect(table.size.height, greaterThan(80));
    expect(table.getDryLayout(table.constraints), table.size);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'fixed padding and border participate in intrinsic column widths',
    (tester) async {
      const side = FlowBoxBorderSide(
        width: FlowLength(2),
        color: FlowBoxColor(0xff00ff00),
        visible: true,
      );
      final style = FlowTableCellStyle(
        padding: padding(
          const FlowBoxInsets(
            top: FlowLength(10),
            right: FlowLength(10),
            bottom: FlowLength(10),
            left: FlowLength(10),
          ),
        ),
        decoration: const FlowDirectionalBoxDecoration(
          leftToRight: FlowBoxDecoration(
            top: side,
            right: side,
            bottom: side,
            left: side,
          ),
          rightToLeft: FlowBoxDecoration(
            top: side,
            right: side,
            bottom: side,
            left: side,
          ),
        ),
      );
      await pumpTable(tester, [cell(style: style), cell()]);
      final table = tester.renderObject<RenderFlowTableLayout>(
        find.byKey(const Key('table')),
      );
      expect(table.logicalWidth, 104);
      expect(table.size.height, 44);
      expect(table.getMinIntrinsicWidth(double.infinity), 104);
      expect(table.getMaxIntrinsicWidth(double.infinity), 104);
      expect(table.getDryLayout(table.constraints), table.size);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('zero width cells and empty table retain finite geometry', (
    tester,
  ) async {
    await pumpTable(tester, [cell(child: const SizedBox.shrink())], columns: 1);
    final table = tester.renderObject<RenderFlowTableLayout>(
      find.byKey(const Key('table')),
    );
    expect(table.size, Size.zero);
    expect(table.getDryLayout(table.constraints), Size.zero);
    await pumpTable(tester, [], columns: 1);
    expect(table.size, Size.zero);
    expect(table.getDryLayout(table.constraints), Size.zero);
    expect(tester.takeException(), isNull);
  });
}
