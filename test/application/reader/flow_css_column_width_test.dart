import 'package:fbooks/application/reader/flow_css_table_dimensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('column and group widths retain own computed values and explicit inheritance', () {
    final document = html.parse(
      '''<table><colgroup id="group" style="width:200px">
      <col id="own" width="80"><col id="auto"><col id="inherit" style="width:inherit">
    </colgroup><tr><td>A</td><td>B</td><td>C</td></tr></table>''',
    );
    final widths = resolveFlowCssColumnWidths(document);
    expect(widths[document.getElementById('group')]?.value, 200);
    expect(widths[document.getElementById('own')]?.value, 80);
    expect(widths[document.getElementById('auto')], isNull);
    expect(widths[document.getElementById('inherit')]?.value, 200);
  });
  test('author cascade overrides width hints and unsupported values keep valid widths', () {
    final document = html.parse(
      r'''<style>col{width:6em}#reset{width:\69 nitial!important}</style>
      <table><colgroup><col id="length" width="80" style="width:50%"><col id="reset" width="80" style="width:100px"></colgroup><tr><td>A</td><td>B</td></tr></table>''',
    );
    final widths = resolveFlowCssColumnWidths(document);
    final length = widths[document.getElementById('length')]!;
    expect(
      length.resolve(fontSize: 18, rootFontSize: 18, containingWidth: 300),
      108,
    );
    expect(widths[document.getElementById('reset')], isNull);
  });
}
