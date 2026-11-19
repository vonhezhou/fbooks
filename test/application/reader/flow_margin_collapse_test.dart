import 'package:fbooks/application/reader/flow_margin_collapse.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  FlowMarginNode<String> leaf(
    String value, {
    double before = 0,
    double after = 0,
  }) => FlowMarginNode(
    value: value,
    before: before,
    after: after,
    hasContent: true,
  );
  test(
    'adjoining positive and negative margins retain independent extrema',
    () {
      var strut = const FlowMarginStrut.zero();
      for (final value in [20.0, -90.0, 100.0, 30.0, -10.0]) {
        strut = strut.merge(FlowMarginStrut.from(value));
      }
      expect(strut.positive, 100);
      expect(strut.negative, -90);
      expect(strut.extent, 10);
      expect(
        FlowMarginStrut.from(-5).merge(FlowMarginStrut.from(-8)).extent,
        -8,
      );
      expect(
        FlowMarginStrut.from(10).merge(FlowMarginStrut.from(5)).extent,
        10,
      );
    },
  );
  test(
    'parent and child outer edges collapse without adding or losing content',
    () {
      final plan = collapseFlowMargins(
        FlowMarginNode(
          value: 'parent',
          before: 10,
          after: 8,
          children: [
            leaf('first', before: 20, after: 4),
            leaf('last', before: 7, after: 30),
          ],
        ),
      );
      expect(plan.before.extent, 20);
      expect(plan.after.extent, 30);
      expect(plan.children.first.before.extent, 0);
      expect(plan.children.last.after.extent, 0);
      final geometry = layoutFlowMarginSequence(plan.children, [40, 50]);
      expect(geometry.offsets, [0, 47]);
      expect(geometry.height, 97);
    },
  );
  test(
    'top and bottom barriers block their respective parent-child collapse',
    () {
      for (final start in [false, true]) {
        final plan = collapseFlowMargins(
          FlowMarginNode(
            value: 'box',
            before: 5,
            after: 10,
            collapseStart: start,
            collapseEnd: !start,
            children: [leaf('text', before: 20, after: 30)],
          ),
        );
        expect(plan.before.extent, start ? 20 : 5);
        expect(plan.after.extent, start ? 10 : 30);
        expect(plan.children.single.before.extent, start ? 0 : 20);
        expect(plan.children.single.after.extent, start ? 30 : 0);
      }
    },
  );
  test(
    'empty nested blocks propagate the whole adjoining strut transitively',
    () {
      final plan = collapseFlowMargins(
        const FlowMarginNode(
          value: 'outer',
          before: 5,
          after: 20,
          children: [FlowMarginNode(value: 'empty', before: 100, after: -90)],
        ),
      );
      expect(plan.through, isTrue);
      expect(plan.before.positive, 100);
      expect(plan.before.negative, -90);
      expect(plan.before.extent, 10);
      expect(plan.after.extent, 0);
      expect(plan.children.single.before.extent, 0);
      expect(plan.children.single.after.extent, 0);
    },
  );
  test(
    'empty sibling chains merge before reducing positive and negative extrema',
    () {
      final plan = collapseFlowMargins(
        FlowMarginNode(
          value: 'root',
          collapseStart: false,
          collapseEnd: false,
          children: [
            leaf('a', after: 20),
            const FlowMarginNode(value: 'empty', before: 100, after: -90),
            leaf('b', before: 30),
          ],
        ),
      );
      final geometry = layoutFlowMarginSequence(plan.children, [10, 0, 10]);
      expect(geometry.offsets, [0, 110, 20]);
      expect(geometry.height, 30);
    },
  );
  test(
    'leading and trailing empty nodes join their corresponding parent edges',
    () {
      final plan = collapseFlowMargins(
        FlowMarginNode(
          value: 'parent',
          before: 3,
          after: 4,
          children: [
            const FlowMarginNode(value: 'before', before: 10, after: -5),
            leaf('body', before: 20, after: 30),
            const FlowMarginNode(value: 'after', before: -12, after: 9),
          ],
        ),
      );
      expect(plan.before.extent, 15);
      expect(plan.after.extent, 18);
      expect(layoutFlowMarginSequence(plan.children, [0, 40, 0]).offsets, [
        0,
        0,
        58,
      ]);
    },
  );
  test(
    'line boxes prevent through collapse even when measured height is zero',
    () {
      final plan = collapseFlowMargins(leaf('line', before: 10, after: -5));
      expect(plan.through, isFalse);
      expect(plan.before.extent, 10);
      expect(plan.after.extent, -5);
    },
  );
  test('empty boxes with two barriers retain internal adjoining margins', () {
    final plan = collapseFlowMargins(
      const FlowMarginNode(
        value: 'barrier',
        collapseStart: false,
        collapseEnd: false,
        children: [
          FlowMarginNode(value: 'a', before: 10, after: -3),
          FlowMarginNode(value: 'b', before: 20, after: -5),
        ],
      ),
    );
    expect(plan.through, isFalse);
    expect(plan.before.extent, 0);
    expect(plan.after.extent, 0);
    final geometry = layoutFlowMarginSequence(plan.children, [0, 0]);
    expect(geometry.offsets, [10, 17]);
    expect(geometry.height, 15);
  });
  test('negative flows retain negative child positions while height stays nonnegative', () {
    final plan = collapseFlowMargins(
      FlowMarginNode(
        value: 'root',
        collapseStart: false,
        collapseEnd: false,
        children: [leaf('body', before: -20, after: -10)],
      ),
    );
    final geometry = layoutFlowMarginSequence(plan.children, [5]);
    expect(geometry.offsets, [-20]);
    expect(geometry.height, 0);
  });
}
