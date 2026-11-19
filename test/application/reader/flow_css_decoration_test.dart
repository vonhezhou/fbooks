import 'package:fbooks/application/reader/flow_css_color.dart';
import 'package:fbooks/application/reader/flow_css_decoration.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  FlowBoxDecoration parse(String style) {
    final document = html.parse('<p id="target" style="$style">Text</p>');
    return resolveFlowCssDecoration(document)[document.getElementById(
      'target',
    )]!;
  }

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
  test('border aliases cannot overwrite unrelated physical edges', () {
    final box = parse(
      'border:3px solid #ff0000;border-inline-width:99px;border-inline-color:#00ff00',
    );
    expect(box.left.width.value, 3);
    expect(box.left.color.argb, 0xffff0000);
  });
  test(
    'border inheritance uses computed zero width for an invisible parent',
    () {
      final document = html.parse(
        '<div style="border:12px none #00ff00;background-color:#1234"><p id="target" style="border:inherit;border-style:solid;background-color:inherit">Text</p></div>',
      );
      final box = resolveFlowCssDecoration(
        document,
      )[document.getElementById('target')]!;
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
      final box = resolveFlowCssDecoration(document).values.single;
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
}
