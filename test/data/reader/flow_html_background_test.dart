import 'dart:typed_data';

import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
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
        preserveBlockStyles: true,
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
          preserveBlockStyles: preserve,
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
        preserveBlockStyles: true,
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
        preserveBlockStyles: true,
        resolveImage: (_) => resolved,
      );
      expect(result.text, parseFlowHtml(input).text);
      expect(result.blocks, hasLength(2));
    }
  });
  test('padding keeps nested boxes, empty spacing and canonical anchors', () {
    const source =
        '<p>A</p><div style="padding:12px"><p id="b">B</p><div style="padding:1em"><p>C</p></div></div><div style="padding:8px"></div><p id="d">D</p>';
    final plain = parseFlowHtml(source);
    final styled = parseFlowHtml(source, preserveBlockStyles: true);
    expect(
      FlowTextIndex.normalize(styled.text),
      FlowTextIndex.normalize(plain.text),
    );
    expect(styled.anchors, plain.anchors);
    expect(styled.blocks[1].children[1].padding!.leftToRight.top.value, 1);
    expect(styled.blocks[2].children, isEmpty);
    expect(styled.blocks[2].padding!.leftToRight.top.value, 8);
    expect(plain.blocks.every((b) => b.kind != FlowBlockKind.group), isTrue);
  });
  test('text direction keywords agree with logical box direction', () {
    final result = parseFlowHtml(
      '<div dir="rtl"><p style="direction:initial">A</p><p dir="ltr" style="direction:unset">B</p><p style="direction:ltr;direction:invalid">C</p><p dir="RTL">D</p><p style="direction:LTR">E</p></div>',
    );
    expect(result.blocks.map((block) => block.rightToLeft), [
      false,
      true,
      false,
      true,
      false,
    ]);
  });
}
