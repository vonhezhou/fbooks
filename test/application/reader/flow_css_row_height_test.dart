import 'package:fbooks/application/reader/flow_css_table_dimensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test(
    'cell heights share hints and cascade but inherit only when requested',
    () {
      final document = html.parse(
        '''<style>td{height:24px}#reset{height:auto!important}</style>
      <table><tr style="height:3em"><td id="hint" height="40">A</td><th id="inherited" style="height:inherit">B</th><td id="reset" height="40" style="height:60px">C</td><th id="auto">D</th></tr></table>''',
      );
      final heights = resolveFlowCssTableHeights(document);
      expect(heights[document.getElementById('hint')]?.value, 24);
      expect(heights[document.getElementById('inherited')]?.value, 3);
      expect(heights[document.getElementById('reset')], isNull);
      expect(heights[document.getElementById('auto')], isNull);
    },
  );
  test(
    'row height honors author cascade over HTML hints and explicit auto',
    () {
      final document = html.parse('''<style>
      tr{height:20px}#important{height:30px!important}
    </style><table>
      <tr height="40"><td>A</td></tr>
      <tr id="important" height="40" style="height:50px"><td>B</td></tr>
      <tr style="height:auto"><td>C</td></tr>
    </table>''');
      final rows = document.querySelectorAll('tr');
      final heights = resolveFlowCssTableHeights(document);
      expect(heights[rows[0]]?.value, 20);
      expect(heights[rows[1]]?.value, 30);
      expect(heights[rows[2]], isNull);
    },
  );

  test(
    'row height is not inherited unless requested and reset keywords use auto',
    () {
      final document = html.parse('''<div style="height:2em"><table style="height:inherit"><tbody style="height:inherit">
      <tr style="height:inherit"><td>A</td></tr>
      <tr><td>B</td></tr>
      <tr height="40" style="height:initial"><td>C</td></tr>
      <tr height="40" style="height:unset"><td>D</td></tr>
    </tbody></table></div>''');
      final rows = document.querySelectorAll('tr');
      final heights = resolveFlowCssTableHeights(document);
      expect(
        heights[rows[0]]?.resolve(
          fontSize: 18,
          rootFontSize: 18,
          containingWidth: 300,
        ),
        36,
      );
      expect(rows.skip(1).map((row) => heights[row]), everyElement(isNull));
    },
  );

  test('unsupported heights keep the previous valid declaration and invalid hints stay absent', () {
    for (final value in [
      '-1px',
      '50%',
      'calc(1em + 2px)',
      'var(--height)',
      '2',
      '1e999px',
    ]) {
      final document = html.parse(
        '<table><tr style="height:24px;height:$value"><td>A</td></tr><tr height="25%"><td>B</td></tr></table>',
      );
      final rows = document.querySelectorAll('tr');
      final heights = resolveFlowCssTableHeights(document);
      expect(heights[rows[0]]?.value, 24, reason: value);
      expect(heights[rows[1]], isNull);
    }
    final document = html.parse(
      '<table><tr height="32"><td>A</td></tr></table>',
    );
    expect(resolveFlowCssTableHeights(document).values.single.value, 32);
  });
}
