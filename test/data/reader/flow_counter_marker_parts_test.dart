import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAYAAAC56t6BAAAAEUlEQVR4nGNwTOn5D8IMGAwAqiUNIaGw7yQAAAAASUVORK5CYII=';
const _body =
    '<ol start="2" style="list-style-type:N"><li id="a">Alpha one.</li><li id="b" value="4">Beta two.</li></ol>';
const _styles =
    '<style>@counter-style N {system:numeric;symbols:url(a.png) "B";prefix:"[";suffix:"]";}</style>';

List<String> _labels(List<FlowListMarkerPart> parts) => parts
    .map(
      (part) => switch (part) {
        FlowListMarkerText() => part.text,
        FlowListMarkerRaster() => '<image>',
      },
    )
    .toList();

void main() {
  test(
    'image affixes and padding project in order and share the parse cache',
    () {
      final reads = <String>[];
      final parsed = parseFlowHtml(
        '<style>@counter-style N {system:numeric;symbols:"0" "1";prefix:url(p.png);negative:url(n.png);pad:3 url(d.png);suffix:url(s.png);}</style><ol start="-1" style="list-style-type:N"><li>Alpha</li><li value="-2">Beta</li></ol>',
        listMarkerMode: FlowListMarkerMode.decoration,
        resolveImage: (path) {
          reads.add(path);
          return base64Decode(_png);
        },
      );
      expect(reads, ['p.png', 'n.png', 'd.png', 's.png']);
      expect(_labels(parsed.blocks.first.markerParts!), [
        '<image>',
        '<image>',
        '<image>',
        '1',
        '<image>',
      ]);
      expect(_labels(parsed.blocks.last.markerParts!), [
        '<image>',
        '<image>',
        '10',
        '<image>',
      ]);
      expect(parsed.blocks.map((b) => b.marker), ['-1. ', '-2. ']);
      expect(parsed.text, 'Alpha\nBeta');
    },
  );

  test('unused negative and zero padding do not decode during projection', () {
    var reads = 0;
    final parsed = parseFlowHtml(
      '<style>@counter-style N {system:cyclic;symbols:"B";negative:url(n.png);pad:0 url(d.png);suffix:"";}</style><ol start="-1" style="list-style-type:N"><li>Alpha</li></ol>',
      listMarkerMode: FlowListMarkerMode.decoration,
      resolveImage: (_) {
        reads++;
        return base64Decode(_png);
      },
    );
    expect(reads, 0);
    expect(parsed.blocks.single.markerParts, isNull);
    expect(parsed.blocks.single.marker, 'B');
  });

  test(
    'mixed counters project only local bytes and keep old canonical ranges',
    () {
      final bytes = base64Decode(_png);
      final reads = <String>[];
      final parsed = parseFlowHtml(
        '$_styles$_body',
        listMarkerMode: FlowListMarkerMode.decoration,
        resolveImage: (path) {
          reads.add(path);
          return bytes;
        },
      );
      expect(reads, ['a.png']);
      expect(_labels(parsed.blocks.first.markerParts!), ['[B', '<image>', ']']);
      expect(_labels(parsed.blocks.last.markerParts!), [
        '[B',
        '<image>',
        '<image>',
        ']',
      ]);
      final first = parsed.blocks.first.markerParts!
          .whereType<FlowListMarkerRaster>()
          .single;
      expect(identical(first.bytes, bytes), isTrue);
      expect(
        identical(
          parsed.blocks.last.markerParts!
              .whereType<FlowListMarkerRaster>()
              .first
              .bytes,
          bytes,
        ),
        isTrue,
      );
      expect(
        () => parsed.blocks.first.markerParts!.clear(),
        throwsUnsupportedError,
      );
      final old = FlowTextIndex(
        FlowChapter(
          index: 0,
          title: '',
          sourceKey: 'epub:parts',
          text: html.parse(_body).body!.text,
        ),
      );
      final current = FlowTextIndex(
        FlowChapter(
          index: 0,
          title: '',
          sourceKey: 'epub:parts',
          text: parsed.text,
          blocks: parsed.blocks,
        ),
      );
      expect(current.text, old.text);
      expect(current.revision, old.revision);
      expect(current.textFor(old.range(9, 17)), 'Beta two.');
      expect(parsed.anchors, {
        'a': [0],
        'b': [9],
      });
      expect(parsed.blocks.map((block) => block.marker), ['[2]', '[4]']);
    },
  );

  test('legacy and lightweight parses do not resolve counter pictures', () {
    var reads = 0;
    Uint8List? resolve(String _) {
      reads++;
      return base64Decode(_png);
    }

    final old = parseFlowHtml('$_styles$_body', resolveImage: resolve);
    final search = parseFlowHtml(
      '$_styles$_body',
      listMarkerMode: FlowListMarkerMode.decoration,
      includeImages: false,
      resolveImage: resolve,
    );
    expect(reads, 0);
    expect(old.blocks.every((block) => block.markerParts == null), isTrue);
    expect(search.blocks.every((block) => block.markerParts == null), isTrue);
    expect(FlowTextIndex.normalize(old.text), '2.Alphaone.4.Betatwo.');
    expect(FlowTextIndex.normalize(search.text), 'Alphaone.Betatwo.');
  });

  test('one unresolved image drops the whole mixed decoration and retries next parse', () {
    const source =
        '<style>@counter-style N {system:alphabetic;symbols:url(a.png) url(b.png);suffix:"";}</style><ol start="4" style="list-style-type:N"><li>A</li><li>B</li></ol>';
    var available = false;
    final reads = <String>[];
    Uint8List? resolve(String path) {
      reads.add(path);
      return path == 'b.png' && !available ? null : base64Decode(_png);
    }

    final failed = parseFlowHtml(
      source,
      listMarkerMode: FlowListMarkerMode.decoration,
      resolveImage: resolve,
    );
    expect(failed.blocks.every((block) => block.markerParts == null), isTrue);
    expect(failed.blocks.map((block) => block.marker), ['4', '5']);
    expect(reads, ['a.png', 'b.png']);
    reads.clear();
    available = true;
    final restored = parseFlowHtml(
      source,
      listMarkerMode: FlowListMarkerMode.decoration,
      resolveImage: resolve,
    );
    expect(restored.blocks.every((block) => block.markerParts != null), isTrue);
    expect(reads, ['a.png', 'b.png']);
    expect(restored.text, failed.text);
  });

  test('list-style-image keeps precedence without decoding counter alternatives', () {
    final reads = <String>[];
    final parsed = parseFlowHtml(
      '$_styles<ol style="list-style-type:N;list-style-image:url(preferred.png)"><li>A</li></ol>',
      listMarkerMode: FlowListMarkerMode.decoration,
      resolveImage: (path) {
        reads.add(path);
        return base64Decode(_png);
      },
    );
    expect(reads, ['preferred.png']);
    expect(parsed.blocks.single.markerImage, isNotNull);
    expect(parsed.blocks.single.markerParts, isNull);
  });

  test('counter parts occur once per wrapped item and preserve direction and position', () {
    final parsed = parseFlowHtml(
      '$_styles<ol dir="rtl" style="list-style-type:N;list-style-position:inside"><li><p>A</p><p>B</p></li><li style="list-style-position:outside">C</li></ol>',
      listMarkerMode: FlowListMarkerMode.decoration,
      resolveImage: (_) => base64Decode(_png),
    );
    expect(parsed.blocks.map((block) => block.markerParts != null), [
      false,
      false,
      true,
    ]);
    expect(parsed.blocks.last.rightToLeft, isTrue);
    expect(parsed.blocks.last.markerOutside, isTrue);
    // First value is the text digit B; only the second value selects an image.
    expect(parsed.blocks.map((block) => block.marker), ['[B]', null, '[2]']);
  });

  test('image-only markers survive an empty textual fallback', () {
    final parsed = parseFlowHtml(
      '<style>@counter-style Blank {symbols:"";suffix:"";} @counter-style N {system:cyclic;symbols:url(a.png);fallback:Blank;suffix:"";}</style><ol style="list-style-type:N"><li>A</li></ol>',
      listMarkerMode: FlowListMarkerMode.decoration,
      resolveImage: (_) => base64Decode(_png),
    );
    expect(parsed.blocks.single.marker, isNull);
    expect(
      parsed.blocks.single.markerParts!.single,
      isA<FlowListMarkerRaster>(),
    );
    expect(parsed.text, 'A');
  });

  test('remote, unsupported and unavailable inline counter images use full text fallback', () {
    var reads = 0;
    for (final reference in [
      'https://remote.test/a.png',
      'file:///a.png',
      'a.svg',
      'data:,',
    ]) {
      final parsed = parseFlowHtml(
        '<style>@counter-style N {symbols:url("$reference");suffix:")";}</style><ol style="list-style-type:N"><li>A</li></ol>',
        listMarkerMode: FlowListMarkerMode.decoration,
        resolveImage: (_) {
          reads++;
          return base64Decode(_png);
        },
      );
      expect(parsed.blocks.single.markerParts, isNull);
      expect(parsed.blocks.single.marker, '1)');
    }
    expect(reads, 0);
  });

  test('data URI parts share bytes and inline MIME policy', () {
    final parsed = parseFlowHtml(
      '<style>@counter-style N {symbols:url("data:image/png;base64,$_png");suffix:"";}</style><ol style="list-style-type:N"><li>A</li><li>B</li></ol>',
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    final first = parsed.blocks.first.markerParts!
        .whereType<FlowListMarkerRaster>()
        .single
        .bytes;
    final last = parsed.blocks.last.markerParts!
        .whereType<FlowListMarkerRaster>()
        .first
        .bytes;
    expect(first, base64Decode(_png));
    expect(identical(first, last), isTrue);
  });
}
