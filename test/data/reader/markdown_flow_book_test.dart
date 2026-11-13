import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/markdown_flow_book.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Markdown headings keep Unicode and generate collision-free anchors',
    () async {
      final book = parseMarkdownForFlow('''# 中文 😀 标题

[Next](#中文-标题-1)

## 中文 😀 标题

<span id="reserved">Reserved</span>

## Reserved

Setext title
------------
''');
      expect(book.inspection.metadata?.title, '中文 😀 标题');
      final contents = book.document('markdown').tableOfContents;
      expect(contents.map((entry) => entry.anchor), [
        '中文-标题',
        '中文-标题-1',
        'reserved-1',
        'setext-title',
      ]);
      final chapter = await book.chapter(0);
      for (final entry in contents) {
        final target = await book.linkContent(
          FlowLinkTarget(chapterIndex: 0, anchor: entry.anchor),
        );
        expect(target, isNotNull);
        expect(
          FlowTextIndex(chapter).validate(target!.locator.textRange!),
          TextRangeStatus.resolved,
        );
      }
      expect(chapter.blocks.first.kind, FlowBlockKind.heading);
      expect(
        chapter.blocks
            .expand((block) => block.inlines)
            .firstWhere((run) => run.text == 'Next')
            .linkTarget
            ?.anchor,
        '中文-标题-1',
      );
    },
  );

  test(
    'Markdown preserves task states, code, tables and inline semantics',
    () async {
      final chapter = await parseMarkdownForFlow('''# Reading

- [x] Done
- [ ] Pending

**Bold**, *italic*, ~~deleted~~, `inline`

> A quote

```dart
  first\n    second
```

| Left | Right |
| ---- | ----- |
| A | B |
''').chapter(0);
      expect(chapter.text, contains('[x] Done'));
      expect(chapter.text, contains('[ ] Pending'));
      final code = chapter.blocks.firstWhere(
        (block) => block.kind == FlowBlockKind.preformatted,
      );
      expect(code.text, contains('  first\n    second'));
      expect(
        chapter.blocks
            .firstWhere((block) => block.kind == FlowBlockKind.table)
            .table!
            .rows
            .last,
        ['A', 'B'],
      );
      final runs = chapter.blocks.expand((block) => block.inlines).toList();
      expect(runs.firstWhere((run) => run.text == 'Bold').strong, true);
      expect(runs.firstWhere((run) => run.text == 'italic').emphasized, true);
      expect(
        runs.firstWhere((run) => run.text == 'deleted').struckThrough,
        true,
      );
      expect(runs.firstWhere((run) => run.text == 'inline').monospace, true);
    },
  );

  test(
    'Markdown uses supplied package resources and rejects external references',
    () async {
      final bytes = Uint8List.fromList([1, 2, 3]);
      final book = parseMarkdownForFlow(
        '''# Resources

![Local](../images/cover.png)
![Remote](https://example.org/image.png)
![File](file:///tmp/image.png)

[Remote link](https://example.org)

<script>unreadableScript()</script>

<p onclick="unreadableEvent()">Safe text.</p>
''',
        sourcePath: 'chapters/readme.md',
        resources: {'images/cover.png': (bytes: bytes, mimeType: 'image/png')},
      );
      final chapter = await book.chapter(0);
      final images = chapter.blocks
          .where((block) => block.kind == FlowBlockKind.image)
          .toList();
      expect(images.first.imageBytes, bytes);
      expect(images.skip(1).every((block) => block.imageBytes == null), true);
      expect(chapter.text, isNot(contains('unreadable')));
      expect(chapter.text, contains('Safe text.'));
      expect((await book.chapter(0, textOnly: true)).text, chapter.text);
      final contents = book.document('markdown').tableOfContents;
      expect(
        await book.linkContent(
          FlowLinkTarget(chapterIndex: 0, anchor: contents.single.anchor),
        ),
        isNotNull,
      );
    },
  );

  test('Markdown footnotes expose text and return references', () async {
    final book = parseMarkdownForFlow('''# Notes

Quoted text[^note].

[^note]: A footnote with **emphasis**.
''');
    final chapter = await book.chapter(0);
    final target = chapter.blocks
        .expand((block) => block.inlines)
        .firstWhere((run) => run.linkTarget?.isFootnote == true)
        .linkTarget!;
    final note = await book.linkContent(target);
    expect(note?.footnote?.text, contains('A footnote with emphasis.'));
    final returned = await book.linkContent(
      note!.footnote!.links.single.target,
    );
    expect(returned, isNotNull);
    expect(
      FlowTextIndex(chapter).validate(returned!.locator.textRange!),
      TextRangeStatus.resolved,
    );
  });

  test('Markdown keeps explicit duplicate HTML anchors ambiguous', () async {
    final book = parseMarkdownForFlow(
      '<p id="same">One</p><p id="same">Two</p>',
    );
    expect(
      await book.linkContent(
        const FlowLinkTarget(chapterIndex: 0, anchor: 'same'),
      ),
      isNull,
    );
    expect(book.document('empty').tableOfContents, isEmpty);
    final empty = parseMarkdownForFlow('');
    expect((await empty.chapter(0)).text, isEmpty);
    expect(empty.inspection.metadata?.title, isNull);
  });
}
