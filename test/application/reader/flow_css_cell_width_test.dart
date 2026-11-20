import 'package:fbooks/application/reader/flow_css_table_dimensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('cell width honors hints, cascade, explicit inheritance and resets', () {
    final document = html.parse(
      '''<style>td{width:24px}#reset{width:auto!important}</style>
      <table><tr style="width:3em"><td id="hint" width="40">A</td><th id="inherited" style="width:inherit">B</th><td id="reset" width="40" style="width:60px">C</td><th id="auto">D</th><th id="hint-only" width="80">E</th></tr></table>''',
    );
    final widths = resolveFlowCssTableWidths(document);
    expect(widths[document.getElementById('hint')]?.value, 24);
    expect(widths[document.getElementById('inherited')]?.value, 3);
    expect(widths[document.getElementById('reset')], isNull);
    expect(widths[document.getElementById('auto')], isNull);
    expect(widths[document.getElementById('hint-only')]?.value, 80);
  });
}
