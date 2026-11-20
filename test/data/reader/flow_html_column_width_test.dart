import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cell width projection preserves spans and canonical text', () {
    const source =
        '''<table><tr><th colspan="2" style="width:8em">Alpha</th><td width="80">Beta</td></tr></table>''';
    final old = parseFlowHtml(source);
    final parsed = parseFlowHtml(source, preserveBlockStyles: true);
    final table = parsed.blocks.single.table!;
    expect(table.cellStyles.single.first.minimumWidth!.value, 8);
    expect(table.cellStyles.single.first.minimumWidth!.unit, FlowLengthUnit.em);
    expect(table.cellStyles.single.last.minimumWidth!.value, 80);
    expect(table.rowLayout.single.cells.first.columnSpan, 2);
    expect(table.rows.single, ['Alpha', 'Beta']);
    expect(parsed.text, old.text);
    expect(old.blocks.single.table!.cellStyles, isEmpty);
  });
  test(
    'column width projection retains spans, group defaults and canonical text',
    () {
      const source = '''<table><colgroup style="width:8em"><col span="2" style="width:6em"><col width="40"></colgroup>
      <tr><td colspan="2">Alpha</td><td>Beta</td></tr></table>''';
      final old = parseFlowHtml(source);
      final parsed = parseFlowHtml(source, preserveBlockStyles: true);
      final table = parsed.blocks.single.table!;
      expect(table.declaredColumns, 3);
      expect(table.columnGroups.single.span, 3);
      expect(table.columnGroups.single.minimumWidth!.value, 8);
      expect(
        table.columnLayout.map(
          (track) => (track.start, track.span, track.minimumWidth!.value),
        ),
        [(0, 2, 6.0), (2, 1, 40.0)],
      );
      expect(table.columnLayout.first.minimumWidth!.unit, FlowLengthUnit.em);
      expect(table.rows.single, ['Alpha', 'Beta']);
      expect(parsed.text, old.text);
      expect(old.blocks.single.table!.columnLayout, isEmpty);
    },
  );
}
