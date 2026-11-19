import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css_background.dart';
import 'package:fbooks/application/reader/flow_css_color.dart';
import 'package:fbooks/application/reader/flow_css_decoration.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

bool applies(String source) => flowCssSupportsApplies(
  source,
  supportsDeclaration: flowCssDeclarationSupport,
);

void main() {
  test(
    'controlled single-layer shorthand queries match supported components',
    () {
      for (final value in [
        'red',
        '#1234',
        'currentColor',
        'none',
        'inherit',
        'initial',
        'unset',
        'url(probe.png)',
        'none center/cover no-repeat',
        'center/contain no-repeat',
        'rgba(1,2,3,.5) url(probe.png) right bottom/contain no-repeat scroll padding-box border-box',
        'url(probe.png) center/auto auto padding-box',
      ]) {
        expect(applies('(background:$value)'), isTrue, reason: value);
      }
    },
  );

  test(
    'unsupported and malformed shorthand values cannot read image resources',
    () {
      for (final value in [
        'url(a.png) url(b.png)',
        'url(a.png)/cover',
        'url(a.png) center/cover/contain',
        'url(a.png) left top bottom',
        'url(a.png) repeat-x no-repeat',
        'url(a.png) fixed',
        'url(a.png) local',
        'url(a.png) border-box',
        'url(a.png) content-box',
        'url(a.png) padding-box border-box content-box',
        'url(a.png) center/100px',
        'url(a.png) center/auto cover',
        'red blue',
        'linear-gradient(red,blue)',
      ]) {
        expect(applies('(background:$value)'), isFalse, reason: value);
        final document = html.parse('<p style="background:$value">Text</p>');
        var reads = 0;
        expect(
          resolveFlowCssBackgrounds(
            document,
            resolveImage: (_) {
              reads++;
              return Uint8List.fromList([1, 2, 3]);
            },
          ),
          isEmpty,
          reason: value,
        );
        expect(reads, 0, reason: value);
      }
      expect(applies('not (background:url(a.png) fixed)'), isTrue);
    },
  );

  test(
    'omitted image retains shorthand geometry for a later image longhand',
    () {
      final document = html.parse(
        '<p style="background:center/contain no-repeat;background-image:url(real.png)">Text</p>',
      );
      final background = resolveFlowCssBackgrounds(
        document,
        resolveImage: (_) => Uint8List.fromList([1, 2, 3]),
      ).values.single;
      expect(
        (background.size, background.repeat, background.x, background.y),
        ('contain', 'no-repeat', .5, .5),
      );
    },
  );

  test(
    'negative percentage positions preserve both image and authored color',
    () {
      const value = '#112233 url(real.png) -10% 120%/contain no-repeat';
      expect(applies('(background:$value)'), isTrue);
      final document = html.parse('<p style="background:$value">Text</p>');
      final background = resolveFlowCssBackgrounds(
        document,
        resolveImage: (_) => Uint8List.fromList([1, 2, 3]),
      ).values.single;
      expect((background.x, background.y), (-.1, 1.2));
      expect(
        resolveFlowCssDecoration(document)
            .values
            .single
            .leftToRight
            .backgroundColor!
            .argb,
        0xff112233,
      );
    },
  );

  test('auto auto and supported box components preserve a real image', () {
    for (final boxes in ['padding-box', 'padding-box border-box']) {
      final document = html.parse(
        '<p style="background:#123 url(real.png) right bottom/auto auto no-repeat scroll $boxes">Text</p>',
      );
      final background = resolveFlowCssBackgrounds(
        document,
        resolveImage: (_) => Uint8List.fromList([1, 2, 3]),
      ).values.single;
      expect(
        (background.size, background.repeat, background.x, background.y),
        ('auto auto', 'no-repeat', 1.0, 1.0),
      );
      expect(
        resolveFlowCssDecoration(document)
            .values
            .single
            .leftToRight
            .backgroundColor!
            .argb,
        0xff112233,
      );
    }
  });

  test('pure color and none reset older image geometry in declaration order', () {
    for (final value in ['#123456', 'none']) {
      final document = html.parse(
        '<p style="background:url(old.png) right bottom/cover no-repeat;background:$value;background-image:url(new.png)">Text</p>',
      );
      final reads = <String>[];
      final background = resolveFlowCssBackgrounds(
        document,
        resolveImage: (reference) {
          reads.add(reference);
          return Uint8List.fromList([1, 2, 3]);
        },
      ).values.single;
      expect(reads, ['new.png']);
      expect(
        (background.size, background.repeat, background.x, background.y),
        ('auto', 'repeat', 0.0, 0.0),
      );
      expect(
        resolveFlowCssDecoration(document)
            .values
            .single
            .leftToRight
            .backgroundColor!
            .argb,
        value == 'none' ? 0 : 0xff123456,
      );
    }
  });

  test('unsupported image geometry preserves the existing color fallback', () {
    final document = html.parse(
      '<p style="background-color:#ff0000;background:#112233 url(unused.png) fixed">Text</p>',
    );
    var reads = 0;
    expect(
      resolveFlowCssBackgrounds(
        document,
        resolveImage: (_) {
          reads++;
          return Uint8List.fromList([1, 2, 3]);
        },
      ),
      isEmpty,
    );
    expect(reads, 0);
    expect(
      resolveFlowCssDecoration(document)
          .values
          .single
          .leftToRight
          .backgroundColor!
          .argb,
      0xff112233,
    );
  });

  test(
    'unknown color syntax retains the previous color while clearing the image',
    () {
      final document = html.parse(
        '<p style="background:#112233 url(old.png);background:bogus">Text</p>',
      );
      expect(resolveFlowCssBackgrounds(document), isEmpty);
      expect(
        resolveFlowCssDecoration(document)
            .values
            .single
            .leftToRight
            .backgroundColor!
            .argb,
        0xff112233,
      );
    },
  );

  test(
    'quoted URI parentheses do not split shorthand or discard its color',
    () {
      const source = 'url("images/a)b.png") right bottom / contain #112233';
      expect(splitFlowCssComponents(source), [
        'url("images/a)b.png")',
        'right',
        'bottom',
        '/',
        'contain',
        '#112233',
      ]);
      expect(applies('(background:$source)'), isTrue);
      final document = html.parse('<p style=\'background:$source\'>Text</p>');
      final reads = <String>[];
      final background = resolveFlowCssBackgrounds(
        document,
        resolveImage: (reference) {
          reads.add(reference);
          return Uint8List.fromList([1, 2, 3]);
        },
      ).values.single;
      expect(reads, ['images/a)b.png']);
      expect(
        (background.x, background.y, background.size),
        (1.0, 1.0, 'contain'),
      );
      expect(
        resolveFlowCssDecoration(document)
            .values
            .single
            .leftToRight
            .backgroundColor!
            .argb,
        0xff112233,
      );
      expect(splitFlowCssComponents('url("broken)'), isNull);
    },
  );

  test('invalid shorthand can recover without changing text or cached image sharing', () {
    final document = html.parse('''<p id="bad" style="background:url(bad.png) center/cover/contain">Alpha</p>
      <p style="background:#123 url(good.png) center/contain">Beta</p>''');
    final reads = <String>[];
    Uint8List? image(String value) {
      reads.add(value);
      return Uint8List.fromList([1, 2, 3]);
    }

    expect(
      resolveFlowCssBackgrounds(document, resolveImage: image),
      hasLength(1),
    );
    expect(reads, ['good.png']);
    final oldText = document.body!.text;
    document.getElementById('bad')!.attributes['style'] =
        'background:#123 url(good.png) center/contain';
    reads.clear();
    final recovered = resolveFlowCssBackgrounds(document, resolveImage: image);
    expect(recovered, hasLength(2));
    expect(reads, ['good.png']);
    expect(
      identical(recovered.values.first.bytes, recovered.values.last.bytes),
      isTrue,
    );
    expect(document.body!.text, oldText);
  });
}
