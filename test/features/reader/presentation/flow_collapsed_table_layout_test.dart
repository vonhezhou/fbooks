import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_collapsed_table_layout.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/features/reader/presentation/flow_table_layout.dart';
import 'package:fbooks/features/reader/presentation/flow_table_selection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

Iterable<FlowTable> tables(List<FlowBlock> blocks) sync* {
  for (final block in blocks) {
    if (block.table != null) yield block.table!;
    yield* tables(block.children);
  }
}

FlowTable parse(String html) =>
    tables(parseFlowHtml(html, preserveBlockStyles: true).blocks).single;

Future<FlowCollapsedTableLayout?> pump(
  WidgetTester tester,
  FlowTable source, {
  bool rtl = false,
  bool dark = false,
  double font = 18,
  bool collapse = true,
  bool fixedBody = false,
}) async {
  final layout = collapse
      ? buildFlowCollapsedTableLayout(
          source,
          fontSize: font,
          rootRightToLeft: rtl,
        )!
      : null;
  final direction = rtl ? TextDirection.rtl : TextDirection.ltr;
  await tester.pumpWidget(
    MaterialApp(
      theme: sourcePreviewTheme(
        buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
      ),
      home: RepaintBoundary(
        key: const Key('collapsed-preview'),
        child: Scaffold(
          backgroundColor: dark ? const Color(0xff101820) : Colors.white,
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: SelectionArea(
              child: Directionality(
                textDirection: direction,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: FlowTableSelection(
                      child: FlowTableLayout(
                        key: const Key('table'),
                        columns: layout?.grid.columns ?? 1,
                        collapsedLayout: layout,
                        textDirection: direction,
                        foreground: dark ? Colors.white : Colors.black,
                        horizontalSpacing: 20,
                        verticalSpacing: 16,
                        children: [
                          for (
                            var index = 0;
                            index <
                                (layout?.grid.cells.length ??
                                    source.rows.length);
                            index++
                          )
                            Builder(
                              builder: (context) {
                                final cell = layout?.grid.cells[index];
                                final row = cell?.sourceRow ?? index;
                                final column = cell?.sourceColumn ?? 0;
                                final inset = layout?.metrics.cells[index];
                                final child = fixedBody
                                    ? const SizedBox(width: 80, height: 30)
                                    : Text(
                                        source.rows[row][column],
                                        style: TextStyle(fontSize: font),
                                        textDirection: direction,
                                      );
                                return FlowTableCellBox(
                                  key: ValueKey('cell-$index'),
                                  style: source.cellStyles[row][column],
                                  fontSize: font,
                                  rootRightToLeft: rtl,
                                  foreground: dark
                                      ? Colors.white
                                      : Colors.black,
                                  textDirection: direction,
                                  textAlign: TextAlign.start,
                                  collapsedBorderInsets: inset == null
                                      ? null
                                      : EdgeInsets.fromLTRB(
                                          rtl
                                              ? inset.inlineEnd
                                              : inset.inlineStart,
                                          inset.top,
                                          rtl
                                              ? inset.inlineStart
                                              : inset.inlineEnd,
                                          inset.bottom,
                                        ),
                                  child: child,
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.pump();
  return layout;
}

Future<Color> pixel(WidgetTester tester, Offset point) =>
    readSourcePreviewPixel(tester, const Key('collapsed-preview'), point);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadSourcePreviewFonts);

  testWidgets('empty row keeps zero track height as in browser sample', (
    tester,
  ) async {
    final source = parse(
      '<table style="border-collapse:collapse"><tr style="border:10px solid green"></tr><tr><td>A</td></tr></table>',
    );
    final layout = (await pump(tester, source, fixedBody: true))!;
    expect(layout.grid.rows, 2);
    expect(layout.grid.cells.single.row, 1);
    final table = tester.renderObject<RenderFlowTableLayout>(
      find.byKey(const Key('table')),
    );
    expect(table.size, const Size(90, 40));
    expect(table.getDryLayout(table.constraints), table.size);
    expect(tester.takeException(), isNull);
  });
  testWidgets('unused trailing columns do not expand the collapsed grid', (
    tester,
  ) async {
    final source = parse(
      '<table style="border-collapse:collapse"><col style="border:2px solid red"><col style="border:10px solid blue"><tr><td>A</td></tr></table>',
    );
    final before = source.text;
    final layout = (await pump(tester, source, fixedBody: true))!;
    expect(source.declaredColumns, 2);
    expect(layout.grid.columns, 1);
    final table = tester.renderObject<RenderFlowTableLayout>(
      find.byKey(const Key('table')),
    );
    expect(table.size, const Size(84, 34));
    expect(table.getDryLayout(table.constraints), table.size);
    expect(source.text, before);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'matches browser outer metrics, ignores spacing and updates modes',
    (tester) async {
      final source = parse(
        '''<table style="border-collapse:collapse"><tr>
      <td style="border-left:2px solid red;border-right:6px solid blue;background:yellow;empty-cells:hide"></td>
      </tr><tr><td style="border-left:20px solid green;border-right:10px solid purple">B</td></tr></table>''',
      );
      await pump(tester, source, fixedBody: true);
      final table = tester.renderObject<RenderFlowTableLayout>(
        find.byKey(const Key('table')),
      );
      expect(table.size, const Size(110, 60));
      expect(table.getDryLayout(table.constraints), table.size);
      expect(table.getMinIntrinsicWidth(double.infinity), 110);
      expect(table.logicalWidth, 110);
      final rect = tester.getRect(find.byKey(const Key('table')));
      expect(
        await pixel(tester, rect.topLeft + const Offset(1, 45)),
        const Color(0xff008000),
      );
      expect(
        await pixel(tester, rect.topLeft + const Offset(30, 15)),
        const Color(0xffffff00),
      );
      await pump(tester, source, fixedBody: true, collapse: false);
      expect(table.size.width, 150); // 80 + 20 + 10 + two 20px gaps.
      expect(table.getDryLayout(table.constraints), table.size);
      expect(
        await pixel(
          tester,
          tester.getTopLeft(find.byKey(const Key('cell-0'))) +
              const Offset(30, 15),
        ),
        Colors.white,
      );
      await pump(tester, source, fixedBody: true);
      expect(table.size, const Size(110, 60));
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'shared edges, joins and source-order geometry at $width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final cellBackground = dark ? '#27313b' : 'white';
          final source = parse(
            '''<table style="border-collapse:collapse;border:3px solid #556677">
          <tr><td rowspan="2" style="padding:8px;border-inline-end:1px solid red;background:$cellBackground">Alpha</td>
          <td style="padding:8px;border-inline-start:8px solid blue;border-bottom:6px solid red;background:$cellBackground">Beta</td></tr>
          <tr><td style="padding:8px;border-inline-start:4px solid green;border-top:3px solid black;background:$cellBackground">Gamma</td></tr>
          <tr><td colspan="2" style="padding:8px;border-top:2px solid #556677;background:yellow;empty-cells:hide"></td></tr></table>''',
          );
          final layout = (await pump(tester, source, rtl: dark, dark: dark))!;
          final table = tester.renderObject<RenderFlowTableLayout>(
            find.byKey(const Key('table')),
          );
          expect(table.getDryLayout(table.constraints), table.size);
          expect(layout.grid.cells.map((c) => c.sourceRow), [0, 0, 1, 2]);
          final alpha = tester.getRect(find.byKey(const Key('cell-0')));
          final beta = tester.getRect(find.byKey(const Key('cell-1')));
          final gamma = tester.getRect(find.byKey(const Key('cell-2')));
          final tableRect = tester.getRect(find.byKey(const Key('table')));
          final sharedX = dark ? alpha.left : alpha.right;
          expect(
            await pixel(tester, Offset(sharedX, beta.center.dy)),
            const Color(0xff0000ff),
          );
          expect(
            await pixel(tester, Offset(sharedX, gamma.center.dy)),
            const Color(0xff008000),
          );
          expect(
            await pixel(tester, tableRect.topLeft + const Offset(.5, .5)),
            const Color(0xff556677),
          );
          expect(
            await pixel(
              tester,
              Offset(dark ? alpha.right - 5 : alpha.left + 5, beta.bottom),
            ),
            dark ? const Color(0xff27313b) : Colors.white,
          );
          final empty = tester.getRect(find.byKey(const Key('cell-3')));
          expect(await pixel(tester, empty.center), const Color(0xffffff00));
          await captureSourcePreview(
            tester,
            const Key('collapsed-preview'),
            '/tmp/fbooks-collapsed-table-$width-$dark.png',
          );

          for (var index = 0; index < layout.grid.cells.length; index++) {
            final cell = tester.renderObject<RenderFlowTableCell>(
              find.byKey(ValueKey('cell-$index')),
            );
            expect(cell.sourceOrder, index);
            if (index < 3) {
              final point = cell.localToGlobal(cell.contentRect.center);
              expect(
                tester
                    .hitTestOnBinding(point)
                    .path
                    .any((entry) => identical(entry.target, cell)),
                isTrue,
              );
            }
          }
          await pump(tester, source, rtl: dark, dark: dark, font: 24);
          expect(table.getDryLayout(table.constraints), table.size);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'translucent joins composite once and transparent winners replace weaker paint',
    (tester) async {
      for (final color in ['rgba(255,0,0,0.5)', 'transparent']) {
        final source = parse(
          '''<table style="border-collapse:collapse;border:6px solid blue">
        <tr><td style="border-top:6px solid $color">A</td></tr></table>''',
        );
        await pump(tester, source, fixedBody: true);
        final rect = tester.getRect(find.byKey(const Key('table')));
        final corner = await pixel(tester, rect.topLeft + const Offset(1, 1));
        final middle = await pixel(
          tester,
          rect.topLeft + Offset(rect.width / 2, 1),
        );
        expect(corner, middle);
        expect(middle.b, greaterThanOrEqualTo(.49));
        expect(middle.r, 1);
      }
    },
  );
}
