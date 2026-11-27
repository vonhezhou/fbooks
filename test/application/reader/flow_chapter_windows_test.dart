import 'dart:convert';

import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  FlowChapter chapter(List<FlowBlock> blocks) => FlowChapter(
    index: 0,
    title: 'Heading',
    sourceKey: 'old:0',
    blocks: blocks,
    text: flowBlocksText(blocks),
  );
  test('paragraph windows preserve styling, whitespace, Unicode and global v1 ranges', () {
    final blocks = [
      for (var i = 0; i < 12; i++)
        FlowBlock.group([
          FlowBlock.text([
            FlowInline(text: ' $i 中文 😀 abc\n def '),
            const FlowInline(text: ' 加粗', strong: true),
          ], kind: i == 0 ? FlowBlockKind.heading : FlowBlockKind.paragraph),
        ], boxKind: FlowBlockKind.paragraph),
    ];
    final original = chapter(blocks);
    final windows = partitionFlowChapter(original, targetCharacters: 32);
    final full = FlowTextIndex(original);
    expect(windows.length, greaterThan(2));
    expect(windows.map((w) => w.content.text).join('\n'), original.text);
    final window = windows[2];
    final local = FlowTextIndex.window(
      content: window.content,
      chapterKey: window.index.chapterKey,
      revision: window.index.revision,
      start: window.start,
      chapterLength: window.index.characterCount,
    );
    expect(local.revision, full.revision);
    final paragraphs = window.content.blocks.map((b) => b.text).toList();
    expect(local.mapParagraphs(paragraphs).first, window.start);
    final selection = local.selectionRange(
      paragraphs,
      0,
      paragraphs.first.length,
      paragraphs.first,
    )!;
    expect(selection.start, window.start);
    expect(full.validate(selection), TextRangeStatus.resolved);
    expect(local.textFor(selection), full.textFor(selection));
    final crossing = full.range(window.start - 2, window.start + 2);
    expect(local.validate(crossing), TextRangeStatus.resolved);
    expect(local.textFor(crossing), isNull);
    expect(window.index.windowAt(window.start), 2);
    expect(
      window.index.windowAt(window.index.characterCount),
      windows.length - 1,
    );
    expect(() => local.range(0, 1), throwsRangeError);
  });

  test('selection across adjacent windows keeps one full chapter quote and revision', () {
    final original = chapter([
      for (var i = 0; i < 12; i++)
        FlowBlock.text([FlowInline(text: '$i repeated 中文 paragraph')]),
    ]);
    final windows = partitionFlowChapter(original, targetCharacters: 25);
    final pieces = windows.skip(3).take(2).toList();
    final text = pieces.map((p) => p.content.text).join('\n');
    final body = FlowChapter(
      index: 0,
      title: '',
      text: text,
      blocks: pieces.expand((p) => p.content.blocks).toList(),
    );
    final projected = FlowTextIndex.window(
      content: body,
      chapterKey: original.sourceKey!,
      revision: pieces.first.index.revision,
      start: pieces.first.start,
      chapterLength: pieces.first.index.characterCount,
    );
    final paragraphs = body.blocks.map((p) => p.text).toList();
    final range = projected.selectionRange(
      paragraphs,
      0,
      paragraphs.join().length,
      paragraphs.join(),
    )!;
    expect(range.start, pieces.first.start);
    expect(range.end, pieces.last.end);
    expect(projected.textFor(range), text);
    expect(FlowTextIndex(original).textFor(range), text);
    expect(FlowTextIndex(original).validate(range), TextRangeStatus.resolved);
  });

  test(
    'complete multi-block style and list containers form atomic windows',
    () {
      final blocks = [
        for (var i = 0; i < 8; i++)
          FlowBlock.group([
            FlowBlock.text([FlowInline(text: '$i 中文 first paragraph')]),
            const FlowBlock.divider(),
            const FlowBlock.text([FlowInline(text: 'second paragraph')]),
          ], isListContainer: i.isEven),
      ];
      final original = chapter(blocks);
      final windows = partitionFlowChapter(original, targetCharacters: 50);
      expect(windows.length, blocks.length);
      expect(windows.map((w) => w.content.text).join('\n'), original.text);
      final full = FlowTextIndex(original);
      for (final (i, window) in windows.indexed) {
        expect(identical(window.content.blocks.single, blocks[i]), isTrue);
        expect(window.index.revision, full.revision);
        expect(window.end - window.start, lessThanOrEqualTo(50));
        expect(window.end, greaterThan(window.start));
        expect(window.index.windowAt(window.start), i);
      }
      // 容器不能为满足窗口预算拆开。
      expect(partitionFlowChapter(original, targetCharacters: 10), isEmpty);
    },
  );

  test('zero-text blocks stay with adjacent text without empty windows', () {
    final paragraph = FlowBlock.text([FlowInline(text: '文字' * 12)]);
    final image = FlowBlock.image(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAYAAAC56t6BAAAAEUlEQVR4nGNwTOn5D8IMGAwAqiUNIaGw7yQAAAAASUVORK5CYII=',
      ),
      imageMediaType: 'image/png',
    );
    final blocks = [
      image,
      paragraph,
      const FlowBlock.divider(),
      image,
      paragraph,
      const FlowBlock.divider(),
      paragraph,
      image,
    ];
    final original = chapter(blocks);
    final windows = partitionFlowChapter(original, targetCharacters: 32);
    expect(windows.length, 3);
    expect(windows.map((w) => w.content.blocks.length), [4, 2, 2]);
    final reconstructed = windows.expand((w) => w.content.blocks).toList();
    for (var i = 0; i < blocks.length; i++) {
      expect(identical(reconstructed[i], blocks[i]), isTrue);
    }
    expect(windows.map((w) => w.content.text).join('\n'), original.text);
    expect(windows.first.index.ends, [24, 48, 72]);
    expect(
      partitionFlowChapter(
        chapter([const FlowBlock.divider()]),
        targetCharacters: 1,
      ),
      isEmpty,
    );
  });

  test('oversized atomic paragraphs and mismatched source stay whole', () {
    final paragraph = FlowBlock.text([FlowInline(text: '文字' * 12)]);
    for (final blocks in [
      [
        paragraph,
        FlowBlock.group([paragraph, paragraph]),
      ],
      [
        paragraph,
        FlowBlock.text([FlowInline(text: '长' * 50)]),
      ],
    ]) {
      expect(
        partitionFlowChapter(chapter(blocks), targetCharacters: 32),
        isEmpty,
      );
    }
    final content = chapter([paragraph, paragraph]);
    expect(
      partitionFlowChapter(
        FlowChapter(
          index: 0,
          title: '',
          text: '${content.text}changed',
          blocks: content.blocks,
        ),
        targetCharacters: 32,
      ),
      isEmpty,
    );
  });
}
