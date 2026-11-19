import 'package:fbooks/application/reader/flow_css_empty_cells.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (value, hidden) in [
    ('show', false),
    ('hide', true),
    ('initial', false),
    ('inherit', true),
    ('unset', true),
  ]) {
    test('empty-cells $value computes inherited and initial values', () {
      final document = html.parse(
        '<table style="empty-cells:hide"><tr><td style="empty-cells:$value"></td></tr></table>',
      );
      expect(
        resolveFlowCssEmptyCells(document)[document.querySelector('td')],
        hidden,
      );
    });
  }
  test('default show and inherited hide propagate through row groups', () {
    final document = html.parse(
      '<table><tr><td></td></tr></table><table style="empty-cells:hide"><tbody><tr><td></td></tr></tbody></table>',
    );
    final values = resolveFlowCssEmptyCells(document);
    expect(document.querySelectorAll('td').map((e) => values[e]), [
      false,
      true,
    ]);
  });
  test(
    'invalid later declaration and escaped keyword preserve valid cascade',
    () {
      final document = html.parse(
        r'<table><tr><td style="empty-cells:hide;empty-cells:bogus"></td><td style="empty-cells:\68 ide"></td></tr></table>',
      );
      final values = resolveFlowCssEmptyCells(document);
      expect(document.querySelectorAll('td').map((e) => values[e]), [
        true,
        true,
      ]);
    },
  );
  test(
    'important author overrides inline and screen group retains its condition',
    () {
      final document = html.parse(
        '<style>@media screen {td{empty-cells:hide!important}} @media print {td{empty-cells:show!important}}</style><table><tr><td style="empty-cells:show"></td></tr></table>',
      );
      expect(
        resolveFlowCssEmptyCells(document)[document.querySelector('td')],
        isTrue,
      );
    },
  );
}
