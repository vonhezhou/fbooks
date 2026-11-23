import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:flutter_test/flutter_test.dart';

HtmlFlowBook book() => HtmlFlowBook(
  formatKey: 'test',
  inspection: const PublicationInspection(),
  preserveBlockStyles: true,
  chapterLayoutFeatures: const {
    'c.html': {FlowLayoutFeature.verticalWriting},
  },
  files: const [
    MapEntry(
      'a.html',
      '<p id="origin">First 中文 <a epub:type="noteref" href="b.html#note">note</a></p>',
    ),
    MapEntry(
      'b.html',
      '<div id="note"><p>Second note <a href="a.html#origin">return</a></p></div><a epub:type="noteref" href="a.html#origin">earlier note</a>',
    ),
    MapEntry('c.html', '<p id="last">Last paragraph.</p>'),
  ],
  chapterKeyPrefixes: const {
    'a.html': 'test:a.html',
    'b.html': 'test:b.html',
    'c.html': 'test:c.html',
  },
);
void main() {
  test('late footnote validation cannot return a finished index after chapter output', () async {
    final source = HtmlFlowBook(
      formatKey: 'late',
      inspection: const PublicationInspection(),
      files: [
        MapEntry(
          'a.html',
          List.generate(
            1025,
            (i) => '<a epub:type="noteref" href="b.html#note$i">note</a>',
          ).join(),
        ),
        MapEntry(
          'b.html',
          List.generate(1025, (i) => '<p id="note$i">Footnote $i.</p>').join(),
        ),
      ],
    );
    final written = <int>[];
    await expectLater(
      source.snapshotTo(
        'late',
        writeChapter: (chapter) async {
          written.add(chapter.index);
        },
      ),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'reason',
          'Flow footnote count exceeded',
        ),
      ),
    );
    expect(written, [0, 1]);
  });

  test('incremental snapshot waits for each consumer before producing the next chapter', () async {
    final firstEntered = Completer<void>();
    final release = Completer<void>();
    final seen = <int>[];
    final future = book().snapshotTo(
      'book',
      writeChapter: (chapter) async {
        seen.add(chapter.index);
        if (chapter.index == 0) {
          firstEntered.complete();
          await release.future;
        }
      },
    );
    await firstEntered.future;
    await Future<void>.delayed(Duration.zero);
    expect(seen, [0]);
    release.complete();
    final index = await future;
    expect(seen, [0, 1, 2]);
    expect(index.document.chapters, hasLength(3));
    expect(
      index.document.chapters.every(
        (c) =>
            c.text.isEmpty &&
            c.blocks.isEmpty &&
            c.inlines.isEmpty &&
            c.embeddedFonts.isEmpty,
      ),
      isTrue,
    );
    expect(index.canonicalTextDigests, hasLength(3));
  });

  test('chapter disk roundtrip preserves indices, canonical ranges and cross-chapter note metadata', () async {
    final root = await Directory.systemTemp.createTemp(
      'flow-chapter-snapshot-',
    );
    addTearDown(() => root.delete(recursive: true));
    final codec = FlowDocumentCodec();
    final original = await book().snapshot('book');
    final index = await book().snapshotTo(
      'book',
      writeChapter: (chapter) async {
        await File('${root.path}/${chapter.index}.json')
            .writeAsBytes(codec.encodeChapter(chapter), flush: true);
      },
    );
    for (var i = 0; i < 3; i++) {
      final chapter = codec.decodeChapter(
        await File('${root.path}/$i.json').readAsBytes(),
      );
      final before = FlowTextIndex(original.document.chapters[i]);
      final after = FlowTextIndex(chapter);
      expect(chapter.index, i);
      expect(chapter.sourceKey, index.document.chapters[i].sourceKey);
      expect(
        index.document.chapters[i].estimatedCharacterCount,
        after.text.length,
      );
      expect(
        index.canonicalTextDigests[i],
        sha256.convert(utf8.encode(after.text)).toString(),
      );
      expect(
        after.validate(before.range(0, before.text.length)),
        TextRangeStatus.resolved,
      );
      expect(
        after.textFor(before.range(0, before.text.length)),
        before.sourceText,
      );
      expect(index.anchors[i], original.anchors[i]);
      expect(
        index.document.chapters[i].layoutFeatures,
        original.document.chapters[i].layoutFeatures,
      );
    }
    expect(index.chapterKeyPrefixes, original.chapterKeyPrefixes);
    expect(
      index.footnotes[1]['note']!.text,
      original.footnotes[1]['note']!.text,
    );
    expect(index.footnotes[1]['note']!.links.single.target.chapterIndex, 0);
    expect(
      index.footnotes[0]['origin']!.text,
      original.footnotes[0]['origin']!.text,
    );
    expect(() => index.canonicalTextDigests.add('bad'), throwsUnsupportedError);
  });

  test('consumer failure propagates and prevents later chapter delivery or a finished index', () async {
    final seen = <int>[];
    final error = FileSystemException('injected disk failure');
    await expectLater(
      book().snapshotTo(
        'book',
        writeChapter: (chapter) async {
          seen.add(chapter.index);
          if (chapter.index == 1) throw error;
        },
      ),
      throwsA(same(error)),
    );
    expect(seen, [0, 1]);
  });

  test('cancellation before work or during consumer prevents later chapters and final index', () async {
    var cancelled = true;
    final seen = <int>[];
    await expectLater(
      book().snapshotTo(
        'book',
        isCancelled: () => cancelled,
        writeChapter: (chapter) async {
          seen.add(chapter.index);
        },
      ),
      throwsA(isA<FlowConversionCancelled>()),
    );
    expect(seen, isEmpty);
    cancelled = false;
    await expectLater(
      book().snapshotTo(
        'book',
        isCancelled: () => cancelled,
        writeChapter: (chapter) async {
          seen.add(chapter.index);
          cancelled = true;
        },
      ),
      throwsA(isA<FlowConversionCancelled>()),
    );
    expect(seen, [0]);
  });

  test('single chapter codec rejects document roots, missing identities and invalid canonical content', () {
    final codec = FlowDocumentCodec();
    const chapter = FlowChapter(
      index: 7,
      title: '',
      text: 'Text',
      sourceKey: 'body:7',
      blocks: [
        FlowBlock.text([FlowInline(text: 'Text')]),
      ],
    );
    final bytes = codec.encodeChapter(chapter);
    expect(codec.decodeChapter(bytes).index, 7);
    expect(() => codec.decode(bytes), throwsFormatException);
    const document = FlowDocument(
      publicationId: 'book',
      chapters: [
        FlowChapter(index: 0, title: '', text: 'Text', sourceKey: 'body:0'),
      ],
    );
    expect(
      () => codec.decodeChapter(codec.encode(document)),
      throwsFormatException,
    );
    for (final invalid in [
      const FlowChapter(index: -1, title: '', text: 'Text', sourceKey: 'bad'),
      const FlowChapter(index: 1, title: '', text: 'Text'),
      const FlowChapter(
        index: 1,
        title: '',
        text: 'Wrong',
        sourceKey: 'bad',
        blocks: [
          FlowBlock.text([FlowInline(text: 'Text')]),
        ],
      ),
    ]) {
      expect(() => codec.encodeChapter(invalid), throwsFormatException);
    }
    final root = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    root['document']['v']['index'] = -1;
    expect(
      () => codec.decodeChapter(utf8.encode(jsonEncode(root))),
      throwsFormatException,
    );
  });
}
