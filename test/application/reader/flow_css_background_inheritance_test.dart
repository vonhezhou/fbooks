import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css_background.dart';
import 'package:fbooks/application/reader/flow_css_decoration.dart';
import 'package:html/parser.dart' as html;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('shorthand inherit copies computed fields and shares image bytes', () {
    final document = html.parse('''<div id="parent" style="background:#123456 url(image.png) right bottom/contain no-repeat">
      <p id="child" style="background:INHERIT">Alpha</p>
      <p id="plain">Beta</p>
    </div>''');
    final reads = <String>[];
    final backgrounds = resolveFlowCssBackgrounds(
      document,
      resolveImage: (reference) {
        reads.add(reference);
        return Uint8List.fromList([1, 2, 3]);
      },
    );
    final parent = backgrounds[document.getElementById('parent')]!;
    final child = backgrounds[document.getElementById('child')]!;
    expect(backgrounds[document.getElementById('plain')], isNull);
    expect(
      (child.size, child.repeat, child.x, child.y),
      ('contain', 'no-repeat', 1.0, 1.0),
    );
    expect(identical(child.bytes, parent.bytes), isTrue);
    expect(reads, ['image.png']);
    final colors = resolveFlowCssDecoration(document);
    expect(
      colors[document.getElementById('child')]!.leftToRight.backgroundColor!.argb,
      0xff123456,
    );
  });

  test('inherit stops at the direct parent computed default', () {
    final document = html.parse(
      '''<div style="background:url(image.png) right bottom/cover no-repeat">
      <section><p id="child" style="background:inherit">Text</p></section>
      <p id="partial" style="background-image:inherit">Partial</p>
    </div>''',
    );
    final backgrounds = resolveFlowCssBackgrounds(
      document,
      resolveImage: (_) => Uint8List.fromList([1, 2, 3]),
    );
    expect(backgrounds[document.getElementById('child')], isNull);
    final partial = backgrounds[document.getElementById('partial')]!;
    expect(
      (partial.size, partial.repeat, partial.x, partial.y),
      ('auto', 'repeat', 0.0, 0.0),
    );
  });

  for (final global in ['initial', 'unset']) {
    test('$global resets geometry and image independently', () {
      final document = html.parse(
        '''<div style="background:url(parent.png) right bottom/cover no-repeat">
        <p id="geometry" style="background:url(image.png) right bottom/cover no-repeat;background-size:$global;background-repeat:$global;background-position:$global">Text</p>
        <p id="image" style="background:url(unused.png);background-image:$global">Image</p>
        <p id="all" style="background:url(unused.png);background:$global">All</p>
      </div>''',
      );
      final reads = <String>[];
      final backgrounds = resolveFlowCssBackgrounds(
        document,
        resolveImage: (reference) {
          reads.add(reference);
          return Uint8List.fromList([1, 2, 3]);
        },
      );
      final geometry = backgrounds[document.getElementById('geometry')]!;
      expect(
        (geometry.size, geometry.repeat, geometry.x, geometry.y),
        ('auto', 'repeat', 0.0, 0.0),
      );
      expect(backgrounds[document.getElementById('image')], isNull);
      expect(backgrounds[document.getElementById('all')], isNull);
      expect(reads, ['parent.png', 'image.png']);
    });
  }

  test('child can inherit an image from an unrenderable parent and repair geometry', () {
    final document = html.parse('''<div id="parent" style="background-image:url(image.png);background-size:100px">
      <p id="child" style="background:inherit;background-size:contain">Text</p>
    </div>''');
    final reads = <String>[];
    final backgrounds = resolveFlowCssBackgrounds(
      document,
      resolveImage: (reference) {
        reads.add(reference);
        return Uint8List.fromList([1, 2, 3]);
      },
    );
    expect(backgrounds.keys, [document.getElementById('child')]);
    expect(backgrounds.values.single.size, 'contain');
    expect(reads, ['image.png']);
  });

  test('missing inherited image is cached and later parse can recover', () {
    final document = html.parse(
      '<div style="background:url(image.png)"><p style="background:inherit">Text</p></div>',
    );
    for (final missing in [true, false]) {
      var reads = 0;
      final backgrounds = resolveFlowCssBackgrounds(
        document,
        resolveImage: (_) {
          reads++;
          return missing ? null : Uint8List.fromList([1, 2, 3]);
        },
      );
      expect(reads, 1);
      expect(backgrounds, hasLength(missing ? 0 : 2));
      expect(document.body!.text, 'Text');
    }
  });

  test('inherit copies values without inheriting declaration priority', () {
    final document = html.parse('''<style>
      div {background:url(parent.png) !important}
      #inherited {background:inherit !important}
    </style><div>
      <p id="own" style="background:url(child.png)">Own</p>
      <p id="inherited" style="background:none">Inherited</p>
    </div>''');
    final reads = <String>[];
    final backgrounds = resolveFlowCssBackgrounds(
      document,
      resolveImage: (reference) {
        reads.add(reference);
        return Uint8List.fromList([reference == 'parent.png' ? 1 : 2]);
      },
    );
    expect(backgrounds[document.getElementById('own')]!.bytes, [2]);
    expect(backgrounds[document.getElementById('inherited')]!.bytes, [1]);
    expect(reads, ['parent.png', 'child.png']);
  });

  test('deep explicit inheritance shares one resource without recursive resolution', () {
    final source = StringBuffer('<div style="background:url(image.png)">');
    for (var index = 0; index < 300; index++) {
      source.write('<div style="background:inherit">');
    }
    source.write('Text');
    for (var index = 0; index <= 300; index++) {
      source.write('</div>');
    }
    final document = html.parse(source.toString());
    var reads = 0;
    final backgrounds = resolveFlowCssBackgrounds(
      document,
      resolveImage: (_) {
        reads++;
        return Uint8List.fromList([1, 2, 3]);
      },
    );
    expect(backgrounds, hasLength(301));
    expect(reads, 1);
    expect(
      identical(backgrounds.values.first.bytes, backgrounds.values.last.bytes),
      isTrue,
    );
  });
}
