import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_margin.dart';
import 'package:fbooks/domain/reading/flow_box_margin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  List<double?> resolved(
    FlowDirectionalBoxMargin value, {
    bool rtl = false,
    double font = 20,
    double width = 300,
  }) {
    final box = value.resolve(rtl);
    return [box.top, box.right, box.bottom, box.left]
        .map(
          (length) => length?.resolve(
            fontSize: font,
            rootFontSize: font,
            containingWidth: width,
          ),
        )
        .toList();
  }

  test(
    'physical and logical margins share cascade priority and dynamic direction',
    () {
      final document = html.parse(
        '<p style="margin:1px 2px 3px 4px;margin-inline-start:-5px!important;margin-inline-end:auto;margin-left:12px">Body</p>',
      );
      final margin = resolveFlowCssMargin(document).values.single;
      expect(resolved(margin), [1, null, 3, -5]);
      expect(resolved(margin, rtl: true), [1, -5, 3, 12]);
    },
  );
  test('relative negative margins reflow and heading em differs from rem', () {
    final document = html.parse(
      '<h1 style="margin:-1em 2rem -10% auto">Title</h1>',
    );
    final margin = resolveFlowCssMargin(document).values.single;
    expect(resolved(margin), [-40, 40, -30, null]);
    expect(resolved(margin, font: 24, width: 500), [-48, 48, -50, null]);
  });
  test('negative absolute lengths retain CSS reference pixel conversions', () {
    final document = html.parse(
      '<p style="margin:-1in -2.54cm -25.4mm -6pc">Body</p>',
    );
    for (final value in resolved(
      resolveFlowCssMargin(document).values.single,
    )) {
      expect(value, closeTo(-96, .00001));
    }
  });
  test('horizontal auto stays distinct from zero while vertical auto computes to zero', () {
    final document = html.parse('<p style="margin:auto">Body</p>');
    expect(resolved(resolveFlowCssMargin(document).values.single), [
      0,
      null,
      0,
      null,
    ]);
  });
  test('logical inherit reads parent logical edges even with reversed child direction', () {
    final document = html.parse(
      '''<div dir="rtl" style="margin-inline:-7px auto;margin-top:3px">
      <p id="logical" dir="ltr" style="margin-inline:inherit">A</p>
      <p id="physical" dir="ltr" style="margin-left:inherit">B</p>
    </div>''',
    );
    final styles = resolveFlowCssMargin(document);
    expect(resolved(styles[document.getElementById('logical')]!), [
      0,
      null,
      0,
      -7,
    ]);
    expect(resolved(styles[document.getElementById('physical')]!), [
      0,
      0,
      0,
      null,
    ]);
  });
  test(
    'explicit inherited em retains parent computed scale and auto is preserved',
    () {
      final document = html.parse(
        '<div style="margin:1em auto"><h1 style="margin:inherit">Title</h1><p>No inheritance</p></div>',
      );
      final styles = resolveFlowCssMargin(document);
      expect(resolved(styles[document.querySelector('h1')]!), [
        20,
        null,
        20,
        null,
      ]);
      expect(styles[document.querySelector('p')], isNull);
    },
  );
  test('initial, unset and later shorthand reset all affected margins', () {
    final document = html.parse(
      '<div style="margin:7px"><p id="a" style="margin:auto;margin:initial">A</p><p id="b" style="margin:-2px;margin:unset">B</p><p id="c" style="margin:auto;margin:1px 2px 3px">C</p></div>',
    );
    final styles = resolveFlowCssMargin(document);
    expect(resolved(styles[document.getElementById('a')]!), [0, 0, 0, 0]);
    expect(resolved(styles[document.getElementById('b')]!), [0, 0, 0, 0]);
    expect(resolved(styles[document.getElementById('c')]!), [1, 2, 3, 2]);
  });
  test('body margin stays controlled by reader preferences including explicit inheritance', () {
    final document = html.parse(
      '<body style="margin:100px"><p style="margin:inherit">Body</p></body>',
    );
    final styles = resolveFlowCssMargin(document);
    expect(styles[document.body], isNull);
    expect(resolved(styles.values.single), [0, 0, 0, 0]);
  });
  for (final invalid in [
    '2',
    'none',
    '1px 2px 3px 4px 5px',
    'calc(1em + 2px)',
    'var(--space)',
    '1e999px',
  ]) {
    test('unsupported margin keeps previous valid declaration: $invalid', () {
      final document = html.parse(
        '<p style="margin:4px;margin:$invalid">Body</p>',
      );
      expect(resolved(resolveFlowCssMargin(document).values.single), [
        4,
        4,
        4,
        4,
      ]);
    });
  }
  test('negative length permission is explicit and does not loosen padding or borders', () {
    expect(parseFlowCssLength('-1px'), isNull);
    expect(parseFlowCssLength('-1px', allowNegative: true)!.value, -1);
  });
}
