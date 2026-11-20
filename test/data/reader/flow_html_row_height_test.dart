import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'row height projection keeps empty layout rows and canonical text identity',
    () {
      const source = '''<table>
      <tr style="height:80px"><td rowspan="3" style="height:3em">Alpha</td><td>Beta</td></tr>
      <tr style="height:2em"></tr>
      <tr height="10"><td>Gamma</td></tr>
    </table>''';
      final old = parseFlowHtml(source);
      final parsed = parseFlowHtml(source, preserveBlockStyles: true);
      final table = parsed.blocks.single.table!;
      expect(table.rowLayout.map((row) => row.sourceIndex), [0, null, 1]);
      expect(table.rowLayout.map((row) => row.minimumHeight?.value), [
        80,
        2,
        10,
      ]);
      expect(table.rowLayout[1].minimumHeight?.unit, FlowLengthUnit.em);
      expect(table.rowLayout.first.cells.first.rowSpan, 3);
      expect(table.cellStyles.first.first.minimumHeight!.value, 3);
      expect(
        table.cellStyles.first.first.minimumHeight!.unit,
        FlowLengthUnit.em,
      );
      expect(parsed.text, old.text);
      expect(old.blocks.single.table!.rowLayout, isEmpty);
    },
  );
}
