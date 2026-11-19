import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css_background.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

bool applies(String source) => flowCssSupportsApplies(
  source,
  supportsDeclaration: flowCssDeclarationSupport,
);

void main() {
  for (final (property, valid, invalid)
      in <(String, List<String>, List<String>)>[
        (
          'background-size',
          ['auto', 'auto auto', 'cover', 'CONTAIN'],
          ['100px', '50% 20%', 'cover contain', 'revert'],
        ),
        (
          'background-repeat',
          [
            'repeat',
            'repeat-x',
            'repeat-y',
            'NO-REPEAT',
            'repeat no-repeat',
            'no-repeat repeat',
            'repeat repeat',
            'no-repeat no-repeat',
          ],
          [
            'round',
            'space',
            'repeat-x no-repeat',
            'repeat repeat repeat',
            'revert',
          ],
        ),
        (
          'background-position',
          ['top', 'right bottom', 'bottom left', '25% 75%', '-10% 120%', '0 0'],
          ['right 10px bottom 20px', '1px', 'center center center', 'revert'],
        ),
        (
          'background-attachment',
          ['scroll', 'SCROLL'],
          ['fixed', 'local', 'scroll fixed', 'revert'],
        ),
        (
          'background-origin',
          ['padding-box', 'PADDING-BOX'],
          ['content-box', 'border-box', 'revert'],
        ),
        (
          'background-clip',
          ['border-box', 'padding-box', 'BORDER-BOX'],
          ['text', 'content-box', 'revert'],
        ),
      ]) {
    test('$property query and actual geometry use one controlled rule', () {
      for (final value in [...valid, 'inherit', 'initial', 'unset']) {
        expect(applies('($property:$value)'), isTrue, reason: value);
        final document = html.parse(
          '<p style="background-image:url(image.png);$property:$value">Text</p>',
        );
        expect(
          resolveFlowCssBackgrounds(
            document,
            resolveImage: (_) => Uint8List.fromList([1, 2, 3]),
          ),
          hasLength(1),
          reason: value,
        );
      }
      for (final value in invalid) {
        expect(applies('($property:$value)'), isFalse, reason: value);
        expect(applies('not ($property:$value)'), isTrue, reason: value);
        final document = html.parse(
          '<p style="background-image:url(image.png);$property:$value">Text</p>',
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
          reason: value,
        );
        expect(reads, 0, reason: value);
      }
    });
  }

  test('background shorthand rejects unrecognized values', () {
    expect(flowCssDeclarationSupport('background', 'anything'), isFalse);
    expect(applies('not (background:anything)'), isTrue);
  });

  test('matching geometry conditions preserve image sharing and text', () {
    final document = html.parse('''<style>
      p {background-image:url(image.png)}
      @supports (background-size:contain) and (background-position:25% 75%) {
        p {background-size:CONTAIN;background-position:25% 75%;background-attachment:SCROLL;background-origin:PADDING-BOX;background-clip:BORDER-BOX}
      }
      @supports (background-repeat:space) {p {background-size:100px}}
    </style><p>Alpha</p><p>Beta</p>''');
    final reads = <String>[];
    final backgrounds = resolveFlowCssBackgrounds(
      document,
      resolveImage: (reference) {
        reads.add(reference);
        return Uint8List.fromList([1, 2, 3]);
      },
    );
    expect(backgrounds, hasLength(2));
    expect(reads, ['image.png']);
    expect(backgrounds.values.first.size, 'contain');
    expect(
      (backgrounds.values.first.x, backgrounds.values.first.y),
      (.25, .75),
    );
    expect(
      identical(backgrounds.values.first.bytes, backgrounds.values.last.bytes),
      isTrue,
    );
    expect(document.body!.text, 'AlphaBeta');
  });
}
