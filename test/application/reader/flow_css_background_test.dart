import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css_background.dart';
import 'package:html/parser.dart' as html;
import 'package:flutter_test/flutter_test.dart';

const _image = 'url("data:image/png;base64,AQID")';

void main() {
  test('unsupported background geometry never reads its image', () {
    for (final declaration in [
      'background-size:100px 20px',
      'background-repeat:round',
      'background-position:right 20px bottom 10px',
      'background-attachment:fixed',
      'background-origin:content-box',
      'background-clip:text',
    ]) {
      final reads = <String>[];
      final document = html.parse(
        '<p style="background-image:url(unused.png);$declaration">Readable</p>',
      );
      expect(
        resolveFlowCssBackgrounds(
          document,
          resolveImage: (reference) {
            reads.add(reference);
            return Uint8List.fromList([1, 2, 3]);
          },
        ),
        isEmpty,
        reason: declaration,
      );
      expect(reads, isEmpty, reason: declaration);
      expect(document.body!.text, 'Readable');
    }
  });

  test('rejected background does not consume a later supported resource', () {
    final document = html.parse('''
      <p style="background-image:url(shared.png);background-size:200px">Skipped</p>
      <p id="first" style="background-image:url(shared.png)">First</p>
      <p id="second" style="background-image:url(shared.png)">Second</p>
      <p style="background-image:url(missing.png)">Missing</p>
      <p style="background-image:url(missing.png)">Missing again</p>
    ''');
    final reads = <String>[];
    Uint8List? resolve(String reference) {
      reads.add(reference);
      return reference == 'shared.png' ? Uint8List.fromList([1, 2, 3]) : null;
    }

    final backgrounds = resolveFlowCssBackgrounds(
      document,
      resolveImage: resolve,
    );
    expect(reads, ['shared.png', 'missing.png']);
    expect(backgrounds.keys, [
      document.getElementById('first'),
      document.getElementById('second'),
    ]);
    expect(
      identical(backgrounds.values.first.bytes, backgrounds.values.last.bytes),
      isTrue,
    );
    document.querySelector('p')!.attributes['style'] =
        'background-image:url(shared.png);background-size:contain';
    reads.clear();
    final recovered = resolveFlowCssBackgrounds(
      document,
      resolveImage: resolve,
    );
    expect(recovered, hasLength(3));
    expect(recovered[document.querySelector('p')]!.size, 'contain');
    expect(reads, ['shared.png', 'missing.png']);
  });

  for (final color in ['red', '#1234', 'rgba(2,4,6,.5)', 'rgb(2 4 6 / .5)']) {
    test('background color component preserves image position and size: $color', () {
      final doc = html.parse(
        '<p style=\'background:$color $_image right bottom / contain no-repeat\'>Text</p>',
      );
      final background = resolveFlowCssBackgrounds(doc).values.single;
      expect(background.bytes, [1, 2, 3]);
      expect((background.x, background.y), (1.0, 1.0));
      expect(background.size, 'contain');
      expect(background.repeat, 'no-repeat');
    });
  }
  test(
    'background cascade honors importance, specificity, inline and resets',
    () {
      final document = html.parse(
        '''<style>
      p {background: $_image left top / cover no-repeat}
      .marked {background-size:contain}
      #last {background-position:right bottom !important}
      p {background-position:25% 75%}
      @media print {p{background-image:none}}
      p:hover {background-image:none}
      </style>
      <p id="first" class="marked">First</p>
      <p id="last" style="background-position:center">Last</p>
      <p id="reset" style="background:none">Reset</p>
      <p id="unsupported" style="background:linear-gradient(red,blue)">Gradient</p>''',
      );
      final backgrounds = resolveFlowCssBackgrounds(document);
      final first = backgrounds[document.getElementById('first')]!;
      final last = backgrounds[document.getElementById('last')]!;
      expect(first.size, 'contain');
      expect(first.repeat, 'no-repeat');
      expect((first.x, first.y), (.25, .75));
      expect((last.x, last.y), (1, 1));
      expect(identical(first.bytes, last.bytes), isTrue);
      expect(backgrounds, hasLength(2));
      expect(document.body!.text, contains('Reset'));
    },
  );

  test(
    'background none resets an earlier important image only at equal priority',
    () {
      final document = html.parse('''<style>
      p {background-image:$_image !important}
      p {background:none}
      #reset{background:none !important}
      </style><p id="kept">Kept</p><p id="reset">Reset</p>''');
      final backgrounds = resolveFlowCssBackgrounds(document);
      expect(backgrounds.keys, [document.getElementById('kept')]);
    },
  );

  test(
    'unsupported geometry and nonlocal resources have no image fallback',
    () {
      final rules = [
        'background-image:url(https://invalid.example/a.png)',
        'background-image:url(file:///tmp/a.png)',
        'background-image:url(data:image/svg+xml;base64,PHN2Zy8+)',
        'background-image:url(data:image/png;base64,!!!)',
        'background-image:$_image; background-size:100px 20px',
        'background-image:$_image; background-attachment:fixed',
        'background-image:$_image; background-origin:content-box',
        'background-image:$_image; background-position:right 20px bottom 10px',
        'background-image:$_image,$_image',
      ];
      for (final rule in rules) {
        final document = html.parse('<p style=\'$rule\'>Readable</p>');
        expect(resolveFlowCssBackgrounds(document), isEmpty, reason: rule);
        expect(document.body!.text, 'Readable');
      }
    },
  );

  test('single keyword and reversed-axis positions retain CSS meanings', () {
    for (final (value, expected) in [
      ('top', (.5, 0.0)),
      ('right', (1.0, .5)),
      ('bottom left', (0.0, 1.0)),
      ('center', (.5, .5)),
    ]) {
      final document = html.parse(
        '<p style=\'background:$_image $value no-repeat\'>Text</p>',
      );
      final background = resolveFlowCssBackgrounds(document).values.single;
      expect((background.x, background.y), expected, reason: value);
    }
  });
}
