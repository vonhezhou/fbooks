import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('混排保留前后锚点与段落边界，缺图不请求外网，块图仍独立', () {
    const html =
        '<p>前<img src="https://invalid.example/a" alt="缺图">'
        '<span id="after">后</span></p><p><img src="cover"/></p>'
        '<p>左<img style="display:block" src="large">右</p>';
    final requests = <String>[];
    final mixed = parseFlowHtml(
      html,
      inlineImages: true,
      resolveImage: (key) {
        requests.add(key);
        return Uint8List(1);
      },
    );
    expect(requests, ['cover', 'large']);
    expect(mixed.blocks.first.text, '前后');
    final missing = mixed.blocks.first.inlines[1];
    expect(missing.imageBytes, isNull);
    expect(missing.imageLayout?.alt, '缺图');
    expect(mixed.anchors['after'], [1]);
    expect(
      mixed.blocks.where((b) => b.kind == FlowBlockKind.image),
      hasLength(2),
    );
    expect(
      FlowTextIndex.normalize(mixed.text),
      FlowTextIndex.normalize(parseFlowHtml(html).text),
    );
  });

  test('SVG raster image wrappers resolve package resources', () {
    final bytes = Uint8List.fromList([1, 2]);
    final result = parseFlowHtml(
      '<svg xmlns:xlink="http://www.w3.org/1999/xlink"><image xlink:href="cover.jpg"/></svg>',
      resolveImage: (value) => value == 'cover.jpg' ? bytes : null,
    );
    expect(result.blocks.single.imageBytes, bytes);
  });
  test('mixed blocks retain text order, nested list markers and normalized anchors', () {
    final result = parseFlowHtml('''
      <html><head><title>Hidden title</title><style>p { font-family: serif; }</style></head>
      <body><h2 id="heading">Heading</h2>Root text
      <p>A <strong id="bold">bold</strong> word.</p>
      <blockquote><p id="quote">Quoted</p></blockquote>
      <ol start="3"><li id="item"><p>One</p><p>continued</p><ul><li>nested</li></ul></li><li value="7">Two</li></ol>
      <pre>line one\n  line two</pre>
      <table id="table"><caption id="caption">Caption</caption><tbody id="group"><tr><td id="cell">Cell <script>secret</script>A</td><td>B</td></tr></tbody></table>
      <p>😀<a name="last">End</a></p><script>alert('secret')</script></body></html>
    ''');
    final texts = result.blocks.map((block) => block.text.trim()).toList();
    expect(texts, [
      'Heading',
      'Root text',
      'A bold word.',
      'Quoted',
      '3. One',
      'continued',
      '• nested',
      '7. Two',
      'line one\n  line two',
      'Caption',
      'Cell A\tB',
      '😀End',
    ]);
    expect(result.blocks.first.kind, FlowBlockKind.heading);
    expect(result.blocks.first.headingLevel, 2);
    expect(
      result.blocks.firstWhere((block) => block.text == 'Quoted').kind,
      FlowBlockKind.quote,
    );
    expect(
      result.blocks.firstWhere((block) => block.text == '• nested').depth,
      1,
    );
    final text = FlowTextIndex.normalize(result.text);
    for (final (anchor, target) in [
      ('heading', 'Heading'),
      ('bold', 'bold'),
      ('quote', 'Quoted'),
      ('item', '3.One'),
      ('caption', 'Caption'),
      ('group', 'CellA'),
      ('cell', 'CellA'),
      ('last', 'End'),
    ]) {
      expect(result.anchors[anchor], [text.indexOf(target)], reason: anchor);
    }
    expect(result.text, isNot(contains('secret')));
  });

  test(
    'duplicate anchors, empty named anchors and br positions stay explicit',
    () {
      final result = parseFlowHtml(
        '<p><a id="same" name="same"></a>A<br><span id="same">😀</span><a name="end"></a>B</p>',
      );
      expect(result.text, 'A\n😀B');
      expect(result.anchors['same'], [0, 1]);
      expect(result.anchors['end'], [3]);
    },
  );

  test('CSS cascade and semantic inline styles become bounded fields', () {
    final result = parseFlowHtml('''
      <style>
        body { font-family: 'Base Family', serif; direction: rtl; }
        p {font-weight:normal;} .chosen {font-weight:bold;} p.chosen {font-weight:600;}
        #selected {font-style:italic !important;}
        @media print { p {font-weight:normal !important;} }
        p::first-letter {font-weight:normal;}
      </style>
      <p id="selected" class="chosen" style="font-style:normal; text-align:center">A<span style="font-weight:normal; font-style:normal; font-family:'Inline, Family'">B</span><u><s>C</s></u><sup>D</sup><code>E</code><span style="font-family:inherit; font-style:inherit">F</span></p>
    ''');
    final block = result.blocks.single;
    expect(block.rightToLeft, true);
    expect(block.alignment, FlowBlockAlignment.center);
    final runs = block.inlines
        .where((run) => run.text.trim().isNotEmpty)
        .toList();
    expect(runs[0].strong, true);
    expect(runs[0].emphasized, true);
    expect(runs[0].fontFamily, 'Base Family');
    expect(runs[1].strong, false);
    expect(runs[1].emphasized, false);
    expect(runs[1].fontFamily, 'Inline, Family');
    expect(runs[2].underlined, true);
    expect(runs[2].struckThrough, true);
    expect(runs[3].script, FlowInlineScript.superscript);
    expect(runs[4].monospace, true);
    expect(runs[5].fontFamily, 'Base Family');
    expect(runs[5].emphasized, true);
  });

  test('only local resources and typed chapter links reach resolvers', () {
    final links = <String>[];
    final images = <String>[];
    final bytes = Uint8List.fromList([1, 2, 3]);
    final result = parseFlowHtml(
      '''
      <p><a href="#local" role="doc-noteref">Note</a><a href="https://example.org">Web</a><a href="javascript:alert(1)">Script</a><a href="fbooks://chapter/1">Chapter</a></p>
      <img src="images/cover.png" alt="Cover"><img src="https://example.org/a.png"><img src="file:///tmp/a.png"><img src="//example.org/a.png">
    ''',
      resolveLink: (value) {
        links.add(value);
        return const FlowLinkTarget(chapterIndex: 1, anchor: 'local');
      },
      resolveImage: (value) {
        images.add(value);
        return bytes;
      },
    );
    expect(links, ['#local', 'fbooks://chapter/1']);
    expect(images, ['images/cover.png']);
    final runs = result.blocks.first.inlines;
    expect(runs.first.linkTarget!.isFootnote, true);
    expect(runs.firstWhere((run) => run.text == 'Web').linkTarget, isNull);
    expect(
      result.blocks
          .where((block) => block.kind == FlowBlockKind.image)
          .first
          .imageBytes,
      same(bytes),
    );
    expect(
      result.blocks
          .where((block) => block.kind == FlowBlockKind.image)
          .skip(1)
          .every((block) => block.imageBytes == null),
      true,
    );
  });

  test('reversed and explicit list values preserve numbering across paragraph children', () {
    final result = parseFlowHtml(
      '<ol reversed><li><p>A</p><p>B</p></li><li value="6">C</li><li>D</li></ol>',
    );
    expect(result.blocks.map((block) => block.text), [
      '3. A',
      'B',
      '6. C',
      '5. D',
    ]);
  });

  test(
    'table images remain available and captions contribute to anchor positions',
    () {
      final bytes = Uint8List(2);
      final result = parseFlowHtml(
        '<table><caption>Caption</caption><tbody id="body"><tr><td>A<img id="picture" src="img.png"></td><td id="second">B</td></tr></tbody></table>',
        resolveImage: (_) => bytes,
      );
      expect(result.blocks.map((block) => block.kind), [
        FlowBlockKind.paragraph,
        FlowBlockKind.table,
        FlowBlockKind.image,
      ]);
      expect(result.blocks.last.imageBytes, same(bytes));
      expect(result.anchors['body'], [7]);
      expect(result.anchors['picture'], [8]);
      expect(result.anchors['second'], [8]);
    },
  );
}
