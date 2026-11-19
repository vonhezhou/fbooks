import 'package:fbooks/application/reader/flow_css_padding.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  List<double> resolved(
    FlowBoxInsets box, {
    double font = 20,
    double width = 300,
  }) => [box.top, box.right, box.bottom, box.left]
      .map(
        (v) => v.resolve(
          fontSize: font,
          rootFontSize: font,
          containingWidth: width,
        ),
      )
      .toList();

  test(
    'padding preserves important, specificity, order and shorthand reset',
    () {
      final document = html.parse(
        '''<style>
    p {padding:1px 2px 3px 4px; padding-left:5px}
    #a {padding:8px 9px !important}
    .item {padding:7px}
    </style><p id="a" class="item" style="padding-left:20px">A</p>
    <p id="b" style="padding:4px; padding-left:6px; padding:10px 12px 14px">B</p>''',
      );
      final styles = resolveFlowCssPadding(document);
      expect(resolved(styles[document.getElementById('a')]!), [8, 9, 8, 9]);
      expect(resolved(styles[document.getElementById('b')]!), [10, 12, 14, 12]);
    },
  );

  test('relative units reflow with font and containing width, headings scale em only', () {
    final document = html.parse(
      '<h1 style="padding:1em 2rem 10% 6pt">Title</h1>',
    );
    final box = resolveFlowCssPadding(document).values.single;
    expect(resolved(box), [40, 40, 30, 8]);
    expect(resolved(box, font: 24, width: 500), [48, 48, 50, 8]);
  });

  test('absolute units use CSS reference pixels', () {
    final document = html.parse(
      '<p style="padding:1in 2.54cm 25.4mm 6pc">Text</p>',
    );
    for (final value in resolved(
      resolveFlowCssPadding(document).values.single,
    )) {
      expect(value, closeTo(96, .00001));
    }
  });

  test('padding does not inherit without explicit inherit, initial and unset reset', () {
    final document = html.parse('''<div style="padding:12px 1em">
      <p id="a">A</p><p id="b" style="padding:inherit">B</p>
      <p id="c" style="padding:9px;padding:initial">C</p>
      <p id="d" style="padding:9px;padding:unset">D</p>
    </div>''');
    final styles = resolveFlowCssPadding(document);
    expect(styles[document.getElementById('a')], isNull);
    expect(resolved(styles[document.getElementById('b')]!), [12, 20, 12, 20]);
    for (final id in ['c', 'd']) {
      expect(resolved(styles[document.getElementById(id)]!), [0, 0, 0, 0]);
    }
  });

  for (final invalid in [
    '-1px',
    'auto',
    '2',
    '1px 2px 3px 4px 5px',
    'calc(1em + 2px)',
    'var(--space)',
    '1e999px',
    '1px -2px',
  ]) {
    test('unsupported padding keeps previous valid declaration: $invalid', () {
      final document = html.parse(
        '<p style="padding:4px;padding:$invalid">Text</p>',
      );
      expect(resolved(resolveFlowCssPadding(document).values.single), [
        4,
        4,
        4,
        4,
      ]);
    });
  }

  test('body padding remains controlled by reading preferences', () {
    final document = html.parse(
      '<body style="padding:100px"><p style="padding:inherit">Text</p></body>',
    );
    final styles = resolveFlowCssPadding(document);
    expect(styles.containsKey(document.body), isFalse);
    expect(resolved(styles.values.single), [0, 0, 0, 0]);
  });
}
