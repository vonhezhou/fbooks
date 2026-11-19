import 'package:fbooks/application/reader/flow_css_table_border_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (value, collapsed) in [
    ('separate', false),
    ('collapse', true),
    ('initial', false),
    ('inherit', true),
    ('unset', true),
  ]) {
    test('border model $value resolves UA and inherited values', () {
      final document = html.parse(
        '<div style="border-collapse:collapse"><table style="border-collapse:$value"><tr><td>A</td></tr></table></div>',
      );
      final values = resolveFlowCssTableBorderModels(document);
      expect(values[document.querySelector('table')], collapsed);
      expect(values[document.querySelector('td')], collapsed);
    });
  }
  test('table UA separate overrides ancestor until author inherit or universal rule', () {
    final document = html.parse(
      '<div style="border-collapse:collapse"><table><tr><td>A</td></tr></table><table style="border-collapse:inherit"><tr><td>B</td></tr></table></div>',
    );
    final values = resolveFlowCssTableBorderModels(document);
    expect(document.querySelectorAll('table').map((e) => values[e]), [
      false,
      true,
    ]);
    final universal = html.parse(
      '<style>*{border-collapse:collapse}</style><table><tr><td>A</td></tr></table>',
    );
    expect(
      resolveFlowCssTableBorderModels(universal)[universal.querySelector(
        'table',
      )],
      isTrue,
    );
  });
  test(
    'invalid later declarations and escaped identifiers retain model identity',
    () {
      final document = html.parse(
        r'<table style="border-collapse:\63 ollapse;border-collapse:bogus"><tr><td>A</td></tr></table>',
      );
      expect(
        resolveFlowCssTableBorderModels(document)[document.querySelector(
          'table',
        )],
        isTrue,
      );
    },
  );
  test(
    'important screen rule overrides inline without applying print model',
    () {
      final document = html.parse(
        '<style>@media screen{table{border-collapse:collapse!important}}@media print{table{border-collapse:separate!important}}</style><table style="border-collapse:separate"><tr><td>A</td></tr></table>',
      );
      expect(
        resolveFlowCssTableBorderModels(document)[document.querySelector(
          'table',
        )],
        isTrue,
      );
    },
  );
}
