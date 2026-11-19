import 'package:fbooks/application/reader/flow_css_color.dart';
import 'package:fbooks/application/reader/flow_css_decoration.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  FlowBoxDecoration parse(String style) {
    final document = html.parse('<p id="target" style="$style">Text</p>');
    return resolveFlowCssDecoration(
      document,
    )[document.getElementById('target')]!.leftToRight;
  }

  for (final style in FlowBoxBorderStyle.values) {
    test('border style identity survives projection: ${style.name}', () {
      final box = parse('border:2px ${style.name} red');
      for (final side in [box.top, box.right, box.bottom, box.left]) {
        expect(side.style, style);
        expect(
          side.visible,
          style != FlowBoxBorderStyle.none &&
              style != FlowBoxBorderStyle.hidden,
        );
      }
      expect(
        box.hasPaint,
        style != FlowBoxBorderStyle.none && style != FlowBoxBorderStyle.hidden,
      );
    });
  }
  test('legacy visible constructor retains its solid and none behavior', () {
    expect(
      const FlowBoxBorderSide(visible: true).style,
      FlowBoxBorderStyle.solid,
    );
    expect(const FlowBoxBorderSide().style, FlowBoxBorderStyle.none);
    expect(
      const FlowBoxBorderSide(style: FlowBoxBorderStyle.hidden).visible,
      isFalse,
    );
  });
  test('logical style inheritance preserves hidden and patterned identities across directions', () {
    final document = html.parse(
      '<div dir="ltr" style="border-left:2px hidden red;border-right:4px dotted blue"><p id="x" dir="rtl" style="border-inline:inherit">Text</p></div>',
    );
    final values = resolveFlowCssDecoration(document);
    for (final rtl in [false, true]) {
      final box = values[document.getElementById('x')]!.resolve(rtl);
      expect(box.left.style, FlowBoxBorderStyle.dotted);
      expect(box.right.style, FlowBoxBorderStyle.hidden);
      expect(box.left.visible, isTrue);
      expect(box.right.visible, isFalse);
    }
  });
  test('initial and unset reset styles while invalid later declarations retain identity', () {
    for (final value in ['initial', 'unset']) {
      expect(
        parse('border:3px dashed red;border-style:$value').top.style,
        FlowBoxBorderStyle.none,
      );
    }
    expect(
      parse('border:3px dashed red;border-style:bogus').top.style,
      FlowBoxBorderStyle.dashed,
    );
  });

  for (final (color, argb) in [
    ('#f00', 0xffff0000),
    ('#f008', 0x88ff0000),
    ('#1122', 0x22111122),
    ('#112233', 0xff112233),
    ('#11223380', 0x80112233),
    ('#0000', 0),
    ('transparent', 0),
    ('rgb(255, 0, 0)', 0xffff0000),
    ('rgba(255, 0, 0, .5)', 0x80ff0000),
    ('rgb(100% 0% 0% / 50%)', 0x80ff0000),
    ('hsl(120, 100%, 50%)', 0xff00ff00),
    ('hsl(.5turn 100% 50% / .5)', 0x8000ffff),
    ('hsl(200grad 100% 50%)', 0xff00ffff),
    ('hsl(-240deg 100% 50%)', 0xff00ff00),
    ('rgb(999 -5 0 / 200%)', 0xffff0000),
  ]) {
    test('controlled color preserves CSS alpha and channels: $color', () {
      expect(parseFlowCssColor(color)!.argb, argb);
      expect(parse('background-color:$color').backgroundColor!.argb, argb);
    });
  }
  test('named color expands through the shared cascade, currentColor stays dynamic', () {
    expect(
      parse('background-color:rebeccapurple').backgroundColor!.argb,
      0xff663399,
    );
    expect(parse('border:solid currentColor').top.color.argb, isNull);
  });
  for (final invalid in [
    '#11',
    '#12345',
    'rgba(1,2)',
    'rgb(1/2 3 4)',
    'rgb(1 2 3 / 4 / 5)',
    'rgb(NaN 0 0)',
    'hsl(0 1 1)',
    'hsl(0,100%,50%,infinity)',
    'color(display-p3 1 0 0)',
    'not-a-color',
  ]) {
    test('unsupported color preserves previous declaration: $invalid', () {
      expect(parseFlowCssColor(invalid), isNull);
      expect(
        parse('background-color:#123456;background-color:$invalid')
            .backgroundColor!
            .argb,
        0xff123456,
      );
    });
  }
  test(
    'border shorthand resets omitted components and respects edge order',
    () {
      final box = parse(
        'border:8px solid #ff0000;border-left-color:#0000ff;border:2px #00ff00;border-top-style:solid',
      );
      expect(box.top.visible, isTrue);
      expect(box.top.width.value, 2);
      expect(box.top.color.argb, 0xff00ff00);
      expect(box.left.visible, isFalse);
      expect(box.left.color.argb, 0xff00ff00);
    },
  );
  test(
    'border four-side forms retain per-edge width, color and fallback style',
    () {
      final box = parse(
        'border-width:1px 2px 3px 4px;border-style:solid dotted none hidden;border-color:#f00 #0f0 #00f #000',
      );
      expect(
        [
          box.top.width.value,
          box.right.width.value,
          box.bottom.width.value,
          box.left.width.value,
        ],
        [1, 2, 3, 4],
      );
      expect(
        [
          box.top.visible,
          box.right.visible,
          box.bottom.visible,
          box.left.visible,
        ],
        [true, true, false, false],
      );
      expect(box.right.color.argb, 0xff00ff00);
    },
  );
  test('logical border aliases affect only corresponding physical edges', () {
    final box = parse(
      'border:3px solid #ff0000;border-inline-width:9px 11px;border-inline-color:#00ff00 #0000ff;border-unknown-width:99px',
    );
    expect(box.left.width.value, 9);
    expect(box.left.color.argb, 0xff00ff00);
    expect(box.right.width.value, 11);
    expect(box.right.color.argb, 0xff0000ff);
    expect(box.top.width.value, 3);
    expect(box.top.color.argb, 0xffff0000);
  });
  test(
    'border inheritance uses computed zero width for an invisible parent',
    () {
      final document = html.parse(
        '<div style="border:12px none #00ff00;background-color:#1234"><p id="target" style="border:inherit;border-style:solid;background-color:inherit">Text</p></div>',
      );
      final box = resolveFlowCssDecoration(
        document,
      )[document.getElementById('target')]!.leftToRight;
      expect(box.top.visible, isTrue);
      expect(box.top.width.value, 0);
      expect(box.top.color.argb, 0xff00ff00);
      expect(box.backgroundColor!.argb, 0x44112233);
    },
  );
  test(
    'border keyword resets and invalid declarations preserve valid state',
    () {
      final box = parse(
        'border:4px solid #ff0000;border-width:-1px;border-style:unknown;border-color:inherit #0f0;border-right:initial',
      );
      expect(box.left.width.value, 4);
      expect(box.left.color.argb, 0xffff0000);
      expect(box.left.visible, isTrue);
      expect(box.right.visible, isFalse);
    },
  );
  test('background shorthand resets color and accepts color with image and size', () {
    expect(
      parse(
        'background-color:#f00;background:url(art.png) center/cover no-repeat',
      ).backgroundColor!.argb,
      0,
    );
    expect(
      parse(
        'background:url(art.png) center / cover no-repeat rgba(0, 0, 255, .5)',
      ).backgroundColor!.argb,
      0x800000ff,
    );
    expect(
      parse('background:#f00;background:unknown').backgroundColor!.argb,
      0xffff0000,
    );
  });
  test(
    'border widths share reader-relative lengths and reject percentages',
    () {
      final document = html.parse(
        '<h1 style="border:1em solid;border-left-width:10%">Title</h1>',
      );
      final box = resolveFlowCssDecoration(document).values.single.leftToRight;
      expect(
        box.left.width.resolve(
          fontSize: 20,
          rootFontSize: 20,
          containingWidth: 300,
        ),
        40,
      );
    },
  );
  test('logical border components inherit independently across opposite directions', () {
    final document = html.parse('''<div dir="ltr" style="border-left:1px solid #ff0000;border-right:5px solid #00ff00">
      <p id="logical" dir="rtl" style="border-inline:inherit">A</p>
      <p id="physical" dir="rtl" style="border:inherit">B</p>
      <p id="mixed" dir="rtl" style="border-right-width:inherit;border-inline-start-color:inherit;border-inline-start-style:inherit">C</p>
    </div>''');
    final styles = resolveFlowCssDecoration(document);
    for (final rootRtl in [false, true]) {
      final logical = styles[document.getElementById('logical')]!.resolve(
        rootRtl,
      );
      expect(logical.right.width.value, 1);
      expect(logical.right.color.argb, 0xffff0000);
      expect(logical.left.width.value, 5);
      expect(logical.left.color.argb, 0xff00ff00);
      final physical = styles[document.getElementById('physical')]!.resolve(
        rootRtl,
      );
      expect(physical.right.width.value, 5);
      expect(physical.right.color.argb, 0xff00ff00);
      final mixed = styles[document.getElementById('mixed')]!.resolve(rootRtl);
      expect(mixed.right.width.value, 5);
      expect(mixed.right.color.argb, 0xffff0000);
      expect(mixed.right.visible, isTrue);
    }
  });

  test('logical border priority shares physical cascade and changes with root direction', () {
    final document = html.parse(
      '''<style>#target {border-left-width:1px!important;border-inline-start-width:7px!important}</style>
      <p id="target" style="border:3px solid #ff0000;border-inline-end-color:#00ff00">Text</p>''',
    );
    final boxes = resolveFlowCssDecoration(
      document,
    )[document.getElementById('target')]!;
    expect(boxes.leftToRight.left.width.value, 7);
    expect(boxes.leftToRight.right.color.argb, 0xff00ff00);
    expect(boxes.rightToLeft.left.width.value, 1);
    expect(boxes.rightToLeft.right.width.value, 7);
    expect(boxes.rightToLeft.left.color.argb, 0xff00ff00);
  });

  test(
    'logical axis resets do not alter other sides and reject invalid forms',
    () {
      final document = html.parse(
        '<p style="border:3px solid #ff0000;border-inline-width:1px 2px 3px;border-block-color:inherit #00ff00;border-inline-end:initial">Text</p>',
      );
      final boxes = resolveFlowCssDecoration(document).values.single;
      expect(boxes.leftToRight.left.width.value, 3);
      expect(boxes.leftToRight.left.visible, isTrue);
      expect(boxes.leftToRight.right.visible, isFalse);
      expect(boxes.rightToLeft.right.visible, isTrue);
      expect(boxes.rightToLeft.left.visible, isFalse);
      expect(boxes.leftToRight.top.color.argb, 0xffff0000);
    },
  );

  test(
    'logical width inherits zero from the correct invisible parent edge',
    () {
      final document = html.parse(
        '<div dir="ltr" style="border-left:8px none #ff0000;border-right:5px solid #00ff00"><p id="target" dir="rtl" style="border-inline:inherit;border-style:solid">Text</p></div>',
      );
      final box = resolveFlowCssDecoration(
        document,
      )[document.getElementById('target')]!.leftToRight;
      expect(box.right.visible, isTrue);
      expect(box.right.width.value, 0);
      expect(box.left.width.value, 5);
    },
  );

  test(
    'cached logical declarations map separately for each element direction',
    () {
      final document = html.parse(
        '<style>.box{border-inline-start:2px solid #ff0000;border-left:4px solid #0000ff}</style><p class="box" id="ltr" dir="ltr">A</p><p class="box" id="rtl" dir="rtl">B</p>',
      );
      final styles = resolveFlowCssDecoration(document);
      final ltr = styles[document.getElementById('ltr')]!.leftToRight;
      final rtl = styles[document.getElementById('rtl')]!.leftToRight;
      expect(ltr.left.width.value, 4);
      expect(ltr.right.visible, isFalse);
      expect(rtl.left.width.value, 4);
      expect(rtl.right.width.value, 2);
      expect(rtl.right.color.argb, 0xffff0000);
    },
  );
}
