import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAYAAAC56t6BAAAAEUlEQVR4nGNwTOn5D8IMGAwAqiUNIaGw7yQAAAAASUVORK5CYII=';

void main() {
  test('decorative list images retain DOM text, revisions and anchors', () {
    const source =
        '<ol start="7" style="list-style-image:url(data:image/png;base64,$_png);list-style-position:inside">'
        '<li id="a">Alpha one.</li><li id="b" value="12">Beta two.</li></ol>';
    final parsed = parseFlowHtml(
      source,
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    final original = FlowTextIndex(
      FlowChapter(
        index: 0,
        title: '',
        sourceKey: 'epub:list',
        text: html.parse(source).body!.text,
      ),
    );
    final projected = FlowTextIndex(
      FlowChapter(
        index: 0,
        title: '',
        sourceKey: 'epub:list',
        text: parsed.text,
        blocks: parsed.blocks,
      ),
    );
    expect(projected.text, original.text);
    expect(projected.revision, original.revision);
    expect(projected.textFor(original.range(9, 17)), 'Beta two.');
    expect(parsed.anchors, {
      'a': [0],
      'b': [9],
    });
    expect(parsed.blocks.map((block) => block.marker), ['7.', '12.']);
    expect(parsed.blocks.every((block) => block.markerImage!.inside), isTrue);
    expect(
      identical(
        parsed.blocks.first.markerImage!.bytes,
        parsed.blocks.last.markerImage!.bytes,
      ),
      isTrue,
    );
    expect(parsed.blocks.first.markerImage!.bytes, base64Decode(_png));
  });

  test('legacy and lightweight search modes do not resolve marker images', () {
    const source =
        '<ol style="list-style-image:url(marker.png)"><li>A</li><li>B</li></ol>';
    var reads = 0;
    Uint8List? image(String path) {
      reads++;
      return base64Decode(_png);
    }

    final legacy = parseFlowHtml(source, resolveImage: image);
    final search = parseFlowHtml(
      source,
      resolveImage: image,
      includeImages: false,
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    expect(reads, 0);
    expect(legacy.blocks.every((block) => block.markerImage == null), isTrue);
    expect(FlowTextIndex.normalize(legacy.text), '1.A2.B');
    expect(FlowTextIndex.normalize(search.text), 'AB');
    expect(search.blocks.every((block) => block.markerImage == null), isTrue);
  });

  test('cascade, shorthand reset, inheritance and wrapped items resolve images once', () {
    var reads = 0;
    final parsed = parseFlowHtml(
      '''<style>
      ol {list-style-image:url(marker.png);list-style-position:inside}
      li.reset {list-style:none} li.outside {list-style-position:outside}
      li.reset {list-style-image:url(other.png)}
      </style><ol><li id="one"><p>A</p><p>B</p></li>
      <li class="reset" style="list-style:none !important">C</li>
      <li class="outside">D<ul><li>E</li></ul></li></ol>''',
      listMarkerMode: FlowListMarkerMode.decoration,
      resolveImage: (path) {
        expect(path, 'marker.png');
        reads++;
        return base64Decode(_png);
      },
    );
    expect(reads, 1);
    expect(parsed.blocks.map((block) => block.markerImage?.inside), [
      true,
      null,
      null,
      false,
      false,
    ]);
    expect(parsed.anchors['one'], [0]);
    expect(FlowTextIndex.normalize(parsed.text), 'ABCDE');
  });

  for (final uri in [
    'https://invalid.test/a.png',
    '//invalid.test/a.png',
    'file:///tmp/a.png',
    'data:image/svg+xml;base64,PHN2Zy8+',
    'data:image/png;base64,!!!',
    'marker.svg',
  ]) {
    test('unsupported list image does not access external resources: $uri', () {
      final parsed = parseFlowHtml(
        '<ul style="list-style-image:url($uri)"><li>Body</li></ul>',
        listMarkerMode: FlowListMarkerMode.decoration,
        resolveImage: (_) => throw StateError('Unexpected resource read'),
      );
      expect(parsed.blocks.single.markerImage, isNull);
      expect(parsed.blocks.single.marker, '•');
      expect(parsed.text, 'Body');
    });
  }
}
