import 'package:fbooks/application/reader/flow_css_text_decoration.dart';
import 'package:fbooks/domain/reading/flow_text_decoration_line.dart';
import 'package:html/parser.dart' as html;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const underline = FlowTextDecorationLine.underline;
  const overline = FlowTextDecorationLine.overline;
  const strike = FlowTextDecorationLine.lineThrough;
  Set<FlowTextDecorationLine> lines(String source, [String selector = '#a']) {
    final doc = html.parse(source);
    return resolveFlowCssTextDecorationLines(doc)[doc.querySelector(selector)]!;
  }

  for (final tag in ['u', 'ins', 's', 'del', 'strike']) {
    test('UA decoration on $tag yields to author none', () {
      expect(lines('<$tag id="a">A</$tag>'), {
        tag == 'u' || tag == 'ins' ? underline : strike,
      });
      expect(
        lines('<$tag id="a" style="text-decoration:none">A</$tag>'),
        isEmpty,
      );
    });
  }
  test(
    'none cannot remove propagated ancestor lines and nested lines accumulate',
    () {
      expect(
        lines(
          '<div style="text-decoration:underline"><p style="text-decoration:none"><s><span id="a" style="text-decoration-line:overline">A</span></s></p></div>',
        ),
        {underline, overline, strike},
      );
    },
  );
  for (final global in ['initial', 'unset']) {
    test('$global resets local decoration and preserves ancestor propagation', () {
      expect(lines('<u id="a" style="text-decoration:$global">A</u>'), isEmpty);
      expect(
        lines(
          '<div style="text-decoration:overline"><u id="a" style="text-decoration:$global">A</u></div>',
        ),
        {overline},
      );
    });
  }
  for (final display in [
    'inline-block',
    'inline-table',
    'inline-flex',
    'inline-grid',
  ]) {
    test('$display blocks ancestor line propagation but retains its own line', () {
      expect(
        lines(
          '<div style="text-decoration:underline"><span id="a" style="display:$display">A</span></div>',
        ),
        isEmpty,
      );
      expect(
        lines(
          '<div style="text-decoration:underline"><span id="a" style="display:$display;text-decoration:overline">A</span></div>',
        ),
        {overline},
      );
    });
  }
  test(
    'inherit copies parent computed property, not all ancestor painted lines',
    () {
      expect(
        lines(
          '<div style="text-decoration:underline"><span><span id="a" style="display:inline-block;text-decoration:inherit">A</span></span></div>',
        ),
        isEmpty,
      );
      expect(
        lines(
          '<div style="text-decoration:underline"><span id="a" style="display:inline-block;text-decoration:inherit">A</span></div>',
        ),
        {underline},
      );
    },
  );
  test('display contents does not add its own lines while ancestor lines pass through', () {
    expect(
      lines(
        '<div style="text-decoration:underline"><span style="display:contents;text-decoration:overline"><span id="a">A</span></span></div>',
      ),
      {underline},
    );
  });
  test(
    'display inherit and initial resolve propagation boundary independently',
    () {
      expect(
        lines(
          '<div style="display:inline-block;text-decoration:overline"><span id="a" style="display:inherit">A</span></div>',
        ),
        isEmpty,
      );
      expect(
        lines(
          '<div style="display:inline-block;text-decoration:overline"><span id="a" style="display:initial">A</span></div>',
        ),
        {overline},
      );
    },
  );
  for (final value in [
    'underline overline line-through',
    'overline underline line-through wavy red',
    'rgba(1,2,3,.5) dashed underline overline line-through',
  ]) {
    test(
      'complete shorthand accepts line combinations and optional style/color: $value',
      () {
        expect(lines('<span id="a" style="text-decoration:$value">A</span>'), {
          underline,
          overline,
          strike,
        });
      },
    );
  }
  for (final value in ['red', 'wavy', 'none dashed #1234', 'blink']) {
    test(
      'valid shorthand without supported painted lines resets local UA: $value',
      () {
        expect(
          lines('<u id="a" style="text-decoration:$value">A</u>'),
          isEmpty,
        );
      },
    );
  }
  for (final value in [
    'none underline',
    'underline underline',
    'red blue underline',
    'solid wavy underline',
    'underline 2px',
    'underline bogus',
    'underline url(image)',
    'inherit underline',
  ]) {
    test(
      'invalid or unsupported shorthand retains previous local declaration: $value',
      () {
        expect(
          lines(
            '<span id="a" style="text-decoration:overline;text-decoration:$value">A</span>',
          ),
          {overline},
        );
      },
    );
  }
  test(
    'longhand, shorthand, importance and source order share one cascade',
    () {
      expect(
        lines(
          '<style>#a{text-decoration:overline!important}span{text-decoration-line:underline!important}</style><span id="a" style="text-decoration:none">A</span>',
        ),
        {overline},
      );
      expect(
        lines(
          '<span id="a" style="text-decoration:underline;text-decoration-line:line-through">A</span>',
        ),
        {strike},
      );
      expect(
        lines(
          '<span id="a" style="text-decoration-line:underline;text-decoration:red">A</span>',
        ),
        isEmpty,
      );
    },
  );
  test('case and escaped line keywords survive parser cleanup', () {
    expect(
      lines(
        r'<span id="a" style="text-decoration-line:\75 nderline OVERLINE">A</span>',
      ),
      {underline, overline},
    );
  });
  test('style and color longhands do not reset painted line types', () {
    expect(
      lines(
        '<span id="a" style="text-decoration:underline;text-decoration-style:wavy;text-decoration-color:red">A</span>',
      ),
      {underline},
    );
  });
}
