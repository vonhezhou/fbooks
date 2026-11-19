import 'dart:typed_data';

import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_background_image.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final bytes = Uint8List.fromList([1, 2, 3]);
  const source = '''<style>
    .outer {background: url(art.png) right bottom / cover no-repeat}
    .inner {background-image:url(art.png)}
  </style><p>Before</p><div class="outer" id="outer">
  <p>Alpha <a href="#end" id="link">link</a></p>
  <div class="inner"><p>Beta</p><p id="end">Gamma</p></div>
  <ol start="5"><li>Delta</li><li>Epsilon</li></ol>
  </div><p>After</p>''';

  test(
    'nested backgrounds retain one container per box and canonical anchors',
    () {
      var reads = 0;
      final plain = parseFlowHtml(source);
      final result = parseFlowHtml(
        source,
        preserveBackgrounds: true,
        resolveImage: (ref) {
          expect(ref, 'art.png');
          reads++;
          return bytes;
        },
      );
      expect(reads, 1);
      expect(result.text, plain.text);
      expect(result.anchors, plain.anchors);
      expect(result.blocks, hasLength(3));
      final outer = result.blocks[1];
      expect(outer.kind, FlowBlockKind.group);
      expect(outer.background!.fit, FlowBackgroundFit.cover);
      expect(outer.background!.repeat, FlowBackgroundRepeat.none);
      expect(outer.background!.x, 1);
      expect(outer.background!.y, 1);
      expect(outer.children, hasLength(4));
      expect(outer.children[1].children, hasLength(2));
      expect(
        identical(outer.background!.bytes, outer.children[1].background!.bytes),
        isTrue,
      );
      expect(outer.children[2].marker, '5.');
      expect(outer.children[3].marker, '6.');
    },
  );

  test(
    'default and lightweight parsing never request background resources',
    () {
      for (final preserve in [false, true]) {
        final parsed = parseFlowHtml(
          source,
          preserveBackgrounds: preserve,
          includeImages: !preserve,
          resolveImage: (_) => throw StateError('unexpected read'),
        );
        expect(
          parsed.blocks.any((b) => b.kind == FlowBlockKind.group),
          isFalse,
        );
      }
    },
  );

  for (final reference in [
    'https://example.org/art.png',
    '//example.org/art.png',
    'file:///art.png',
    'data:image/svg+xml;base64,PHN2Zy8+',
    'art.svg',
  ]) {
    test('background rejects external or unsupported reference $reference', () {
      final parsed = parseFlowHtml(
        '<p style="background-image:url($reference)">Text</p>',
        preserveBackgrounds: true,
        resolveImage: (_) => throw StateError('unexpected read'),
      );
      expect(parsed.blocks.single.kind, FlowBlockKind.paragraph);
      expect(parsed.text, 'Text');
    });
  }

  test('missing background and empty containers preserve surrounding text', () {
    const input =
        '<p>A</p><div style="background-image:url(art.png)"></div><p>B</p>';
    for (final resolved in [null, bytes]) {
      final result = parseFlowHtml(
        input,
        preserveBackgrounds: true,
        resolveImage: (_) => resolved,
      );
      expect(result.text, parseFlowHtml(input).text);
      expect(result.blocks, hasLength(2));
    }
  });
}
