import 'package:fbooks/application/reader/flow_collapsed_border.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:flutter_test/flutter_test.dart';

FlowCollapsedBorderCandidate border(
  FlowBoxBorderStyle style, {
  double width = 2,
  FlowCollapsedBorderOrigin origin = FlowCollapsedBorderOrigin.cell,
  int? color = 0xffff0000,
}) => FlowCollapsedBorderCandidate(
  side: FlowBoxBorderSide(style: style, color: FlowBoxColor(color)),
  width: width,
  origin: origin,
);

void winner(
  FlowCollapsedBorderCandidate expected,
  FlowCollapsedBorderCandidate other,
) {
  expect(resolveFlowCollapsedBorder([expected, other]), same(expected));
  expect(resolveFlowCollapsedBorder([other, expected]), same(expected));
}

void main() {
  for (final style in FlowBoxBorderStyle.values.where(
    (s) => s != FlowBoxBorderStyle.hidden,
  )) {
    test(
      'hidden suppresses wider ${style.name} from a more specific owner',
      () {
        final hidden = border(
          FlowBoxBorderStyle.hidden,
          width: 0,
          origin: FlowCollapsedBorderOrigin.table,
        );
        winner(hidden, border(style, width: 100));
        expect(hidden.usedWidth, 0);
      },
    );
  }
  test('none is weaker than a zero-width nonhidden style', () {
    final visible = border(
      FlowBoxBorderStyle.inset,
      width: 0,
      origin: FlowCollapsedBorderOrigin.table,
    );
    winner(visible, border(FlowBoxBorderStyle.none, width: 100));
    expect(border(FlowBoxBorderStyle.none, width: 100).usedWidth, 0);
  });
  test('width dominates style and owner after hidden and none checks', () {
    winner(
      border(
        FlowBoxBorderStyle.inset,
        width: 3,
        origin: FlowCollapsedBorderOrigin.table,
      ),
      border(FlowBoxBorderStyle.double, width: 2),
    );
  });
  const styles = [
    FlowBoxBorderStyle.double,
    FlowBoxBorderStyle.solid,
    FlowBoxBorderStyle.dashed,
    FlowBoxBorderStyle.dotted,
    FlowBoxBorderStyle.ridge,
    FlowBoxBorderStyle.outset,
    FlowBoxBorderStyle.groove,
    FlowBoxBorderStyle.inset,
  ];
  for (var i = 0; i < styles.length - 1; i++) {
    test(
      'equal width style priority ${styles[i].name} above ${styles[i + 1].name}',
      () {
        winner(
          border(styles[i], origin: FlowCollapsedBorderOrigin.table),
          border(styles[i + 1]),
        );
      },
    );
  }
  const origins = [
    FlowCollapsedBorderOrigin.cell,
    FlowCollapsedBorderOrigin.row,
    FlowCollapsedBorderOrigin.rowGroup,
    FlowCollapsedBorderOrigin.column,
    FlowCollapsedBorderOrigin.columnGroup,
    FlowCollapsedBorderOrigin.table,
  ];
  for (var i = 0; i < origins.length - 1; i++) {
    test(
      'equal style and width owner priority ${origins[i].name} above ${origins[i + 1].name}',
      () {
        winner(
          border(FlowBoxBorderStyle.solid, origin: origins[i], color: 0),
          border(FlowBoxBorderStyle.solid, origin: origins[i + 1]),
        );
      },
    );
  }
  test('complete ties preserve caller geometry order without color or input sorting', () {
    final first = border(FlowBoxBorderStyle.solid, color: 0);
    final second = border(FlowBoxBorderStyle.solid, color: 0xff0000ff);
    expect(resolveFlowCollapsedBorder([first, second]), same(first));
    expect(resolveFlowCollapsedBorder([second, first]), same(second));
  });
  test(
    'no candidate stays absent and a single patterned side retains its color',
    () {
      expect(resolveFlowCollapsedBorder([]), isNull);
      final single = border(FlowBoxBorderStyle.dashed, color: null);
      expect(resolveFlowCollapsedBorder([single]), same(single));
      expect(single.side.color.argb, isNull);
      expect(single.usedWidth, 2);
    },
  );
}
