import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/reading_locator.dart' as reading;
import 'package:fbooks/features/reader/presentation/epub_fixed_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  FlowChapter page({
    int left = 0,
    int top = 0,
    int indent = 20,
    String extra = '',
    String first = 'abc def gh',
    Uint8List? picture,
  }) {
    final art = picture == null
        ? ''
        : '<div><p class="art"><img src="paper.png"/></p></div>';
    return FlowChapter(
      index: 0,
      title: 'Poem',
      text: 'abc def gh\nabc def gh',
      layoutFeatures: const {FlowLayoutFeature.fixedLayout},
      blocks: [
        if (picture != null) FlowBlock.image(picture),
        for (int i = 0; i < 2; i++)
          const FlowBlock.text([FlowInline(text: 'abc def gh')]),
      ],
      fixedLayoutHtml:
          '''
<html dir="ltr"><head><meta name="viewport" content="width=180,height=100"/>
<style>
body {width:180px;height:100px;margin:0}
.art,img {width:180px;height:100px;margin:0;z-index:-2}
.art {position:relative} img {position:absolute}
.col {position:absolute;margin:0;top:0;left:90px}
#second {left:${left}px;top:${top}px}
p {position:relative;width:50px;line-height:120%;font-size:10px;color:#000000;margin:0 0 0 20px;text-indent:-${indent}px}
.art {text-indent:0}
$extra
</style></head><body><section>$art<div class="col"><p>$first</p></div>
<div id="second" class="col"><p>abc def gh</p></div></section></body></html>''',
    );
  }

  testWidgets(
    'continuations keep source ranges even when the right column comes first',
    (tester) async {
      final chapter = page();
      final layout = FixedPageLayout.parse(chapter)!;
      final hits = <reading.TextRange>[];
      await tester.pumpWidget(MaterialApp(home: layout.buildPage(hits.add)));
      final starts = find.text('abc def', findRichText: true);
      final ends = find.text('gh', findRichText: true);
      final scale = tester.getRect(starts.first).width / 70;
      expect(
        tester.getTopLeft(ends.first).dx - tester.getTopLeft(starts.first).dx,
        closeTo(20 * scale, 0.01),
      );
      expect(
        tester.getTopLeft(starts.first).dx,
        greaterThan(tester.getTopLeft(starts.last).dx),
      );
      await tester.tap(ends.last);
      await tester.tap(ends.first);
      expect(hits.map((r) => r.start), [8, 0]);
      expect(hits.map(FlowTextIndex(chapter).textFor), [
        'abc def gh',
        'abc def gh',
      ]);
    },
  );
  test(
    'rejects overlapping columns, overflow, unknown styles and changed text',
    () {
      for (final chapter in [
        page(left: 65),
        page(left: 21, extra: 'p{font-size:5px}'),
        page(first: 'abc def gh<script></script>'),
        page(first: 'abc def gh<img src="a"/><img src="b"/>'),
        page(top: 80),
        page(indent: 21),
        page(first: 'abc Xef gh'),
        page(extra: 'p{opacity:0}'),
        page(extra: 'p{transform:rotate(5deg)}'),
        page(extra: '@import "unknown.css";'),
      ]) {
        expect(
          FixedPageLayout.parse(chapter),
          isNull,
          reason: chapter.fixedLayoutHtml,
        );
      }
    },
  );
  test('illustrations must decode and leave all glyphs clear', () async {
    final bitmap = image.Image(width: 180, height: 100)
      ..clear(image.ColorRgb8(255, 255, 255));
    bitmap.setPixelRgb(5, 80, 0, 0, 0);
    final safe = page(picture: image.encodePng(bitmap));
    expect(FixedPageLayout.parse(safe), isNull);
    expect(await FixedPageLayout.prepare(safe), isNotNull);
    bitmap.setPixelRgb(5, 6, 0, 0, 0);
    expect(
      await FixedPageLayout.prepare(page(picture: image.encodePng(bitmap))),
      isNull,
    );
    expect(
      await FixedPageLayout.prepare(
        page(picture: Uint8List.fromList([0xff, 0xd8])),
      ),
      isNull,
    );
  });
}
