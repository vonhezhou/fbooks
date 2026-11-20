import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/flow_html_table_span.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final source in <String?>[
    null,
    '',
    ' ',
    '-1',
    '-0',
    'text',
    '\v2',
    '１２',
    '\u00a02',
  ]) {
    test('invalid or absent span defaults to one: $source', () {
      expect(parseFlowHtmlTableSpan(source), 1);
      expect(parseFlowHtmlTableSpan(source, rows: true), 1);
    });
  }
  for (final (source, columns, rows) in [
    ('0', 1, 0),
    ('2', 2, 2),
    (' \t\n+3rest', 3, 3),
    ('2.5', 2, 2),
    ('1e5', 1, 1),
    ('0x20', 1, 0),
    ('9999', 1000, 9999),
    ('65535', 1000, 65534),
    ('${'0' * 4096}2', 2, 2),
    ('9' * 4096, 1000, 65534),
  ]) {
    test(
      'HTML numeric prefix and bounds: columns=$columns rows=$rows length=${source.length}',
      () {
        expect(parseFlowHtmlTableSpan(source), columns);
        expect(parseFlowHtmlTableSpan(source, rows: true), rows);
      },
    );
  }
  test('row groups, empty layout rows and spans leave source matrices and anchors intact', () {
    const source = '''<table><caption>Title</caption>
      <thead><tr><th id="head" colspan="&#50;">Head</th></tr></thead>
      <tbody><tr><td id="a" rowspan="+0tail">Alpha</td><td>Beta</td></tr><tr></tr><tr><td id="c" colspan="3">Gamma</td></tr></tbody>
      <tbody><tr><td rowspan="99999999999999999999999999">Delta</td></tr></tbody>
      <tfoot><tr><td colspan="0">Footer</td></tr></tfoot></table>''';
    final full = parseFlowHtml(source, preserveBlockStyles: true);
    final legacy = parseFlowHtml(source);
    final table = full.blocks.single.children.singleWhere((b) => b.table != null).table!;
    final old = legacy.blocks.singleWhere((b) => b.table != null).table!;
    expect(table.rows, old.rows);
    expect(table.cellInlines.map((row) => row.length), [1, 2, 1, 1, 1]);
    expect(table.rowLayout.map((row) => row.sourceIndex), [
      0,
      1,
      null,
      2,
      3,
      4,
    ]);
    expect(table.rowLayout.map((row) => row.group), [1, 2, 2, 2, 3, 4]);
    expect(table.rowLayout.first.cells.single.columnSpan, 2);
    expect(table.rowLayout[1].cells.first.rowSpan, 0);
    expect(table.rowLayout[2].cells, isEmpty);
    expect(table.rowLayout[3].cells.single.columnSpan, 3);
    expect(table.rowLayout[4].cells.single.rowSpan, 65534);
    expect(table.rowLayout.last.cells.single.columnSpan, 1);
    expect(old.rowLayout, isEmpty);
    expect(
      FlowTextIndex.normalize(full.text),
      FlowTextIndex.normalize(legacy.text),
    );
    expect(full.anchors, legacy.anchors);
    expect(full.anchors.keys, containsAll(['head', 'a', 'c']));
    expect(
      () => table.rowLayout.add(table.rowLayout.first),
      throwsUnsupportedError,
    );
    expect(
      () => table.rowLayout.first.cells.add(table.rowLayout.first.cells.first),
      throwsUnsupportedError,
    );
  });
  test('nested table cells do not enter outer structural rows', () {
    final result = parseFlowHtml(
      '<table><tr><td colspan="2">Outer<table><tr><td rowspan="0">Inner</td></tr></table></td></tr></table>',
      preserveBlockStyles: true,
    );
    final table = result.blocks.single.table!;
    expect(table.rowLayout, hasLength(1));
    expect(table.rowLayout.single.cells, hasLength(1));
    expect(table.rowLayout.single.cells.single.columnSpan, 2);
    expect(table.rows.single.single, 'OuterInner');
  });
}
