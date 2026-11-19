import 'package:fbooks/application/reader/flow_css_table_spacing.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  void check(
    String source,
    double horizontal,
    double vertical, {
    FlowLengthUnit hUnit = FlowLengthUnit.pixels,
    FlowLengthUnit vUnit = FlowLengthUnit.pixels,
  }) {
    final document = html.parse(source);
    final spacing = resolveFlowCssTableSpacing(
      document,
    )[document.querySelector('table')]!;
    expect(spacing.horizontal.value, horizontal);
    expect(spacing.vertical.value, vertical);
    expect(spacing.horizontal.unit, hUnit);
    expect(spacing.vertical.unit, vUnit);
  }

  test('HTML UA default differs from initial and inherited values', () {
    check('<table></table>', 2, 2);
    check('<table style="border-spacing:initial"></table>', 0, 0);
    check(r'<table style="border-spacing:\69 nitial"></table>', 0, 0);
    check('<div style="border-spacing:3px 4px"><table></table></div>', 2, 2);
    for (final value in ['inherit', 'unset']) {
      check(
        '<div style="border-spacing:3px 4px"><table style="border-spacing:$value"></table></div>',
        3,
        4,
      );
    }
  });
  test(
    'attribute hints override UA and lose to universal and important authors',
    () {
      check('<table cellspacing="8"></table>', 8, 8);
      check('<table cellspacing="0"></table>', 0, 0);
      check('<table cellspacing="bad"></table>', 2, 2);
      check(
        '<style>*{border-spacing:0}</style><table cellspacing="8"></table>',
        0,
        0,
      );
      check(
        '<style>table{border-spacing:7px!important}</style><table cellspacing="8" style="border-spacing:3px"></table>',
        7,
        7,
      );
    },
  );
  for (final value in [
    '-1px',
    '1%',
    '1px 2%',
    '1px 2px 3px',
    'auto',
    'calc(1px + 2px)',
    '1',
    'NaNpx',
  ]) {
    test('invalid spacing $value preserves previous valid declaration', () {
      check(
        '<table style="border-spacing:3px 4px;border-spacing:$value"></table>',
        3,
        4,
      );
    });
  }
  test('relative and absolute nonpercentage units retain independent axes', () {
    check(
      '<table style="border-spacing:1em 2rem"></table>',
      1,
      2,
      hUnit: FlowLengthUnit.em,
      vUnit: FlowLengthUnit.rootEm,
    );
    check('<table style="border-spacing:3pt 1pc"></table>', 4, 16);
    check('<table style="border-spacing:0"></table>', 0, 0);
    check('<table style="border-spacing:1px/**/2px"></table>', 1, 2);
  });
}
