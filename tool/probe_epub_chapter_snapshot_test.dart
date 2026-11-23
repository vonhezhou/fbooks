// 显式本地探针：只输出统计与摘要，章节内容保留在调用方指定的隔离目录。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final input = Platform.environment['FBOOKS_CHAPTER_SAMPLE'];
  final output = Platform.environment['FBOOKS_CHAPTER_OUTPUT'];
  if (input == null || output == null) {
    throw ArgumentError('Set FBOOKS_CHAPTER_SAMPLE and FBOOKS_CHAPTER_OUTPUT');
  }
  test(
    'real EPUB incremental chapter snapshot and independent disk reads',
    () async {
      final source = File(input);
      final root = Directory(output);
      if (root.existsSync()) {
        throw ArgumentError('Use a new isolated output directory');
      }
      await root.create(recursive: true);
      final bytes = await source.readAsBytes();
      final digest = sha256.convert(bytes).toString();
      final converted = await EpubFlowConverter().convert(bytes);
      final codec = FlowDocumentCodec();
      var count = 0;
      var totalBytes = 0;
      var maxBytes = 0;
      var totalCharacters = 0;
      final index = await converted.book.snapshotTo(
        'chapter-probe',
        writeChapter: (chapter) async {
          expect(chapter.index, count++);
          final encoded = codec.encodeChapter(chapter);
          final file = File('${root.path}/chapter-${chapter.index}.json');
          await file.writeAsBytes(encoded, flush: true);
          totalBytes += encoded.length;
          if (encoded.length > maxBytes) maxBytes = encoded.length;
          final restored = codec.decodeChapter(await file.readAsBytes());
          final before = FlowTextIndex(chapter);
          final after = FlowTextIndex(restored);
          totalCharacters += after.text.length;
          expect(after.text, before.text);
          expect(restored.sourceKey, chapter.sourceKey);
          if (before.text.isNotEmpty) {
            final start = before.text.length > 50 ? before.text.length - 50 : 0;
            final range = before.range(start, before.text.length);
            expect(after.validate(range), TextRangeStatus.resolved);
            expect(after.textFor(range), before.textFor(range));
          }
        },
      );
      final reads = {count - 1, 0, count ~/ 2}.toList();
      for (final i in reads) {
        final chapter = codec.decodeChapter(
          await File('${root.path}/chapter-$i.json').readAsBytes(),
        );
        final text = FlowTextIndex(chapter).text;
        expect(chapter.index, i);
        expect(
          sha256.convert(utf8.encode(text)).toString(),
          index.canonicalTextDigests[i],
        );
        expect(text.length, index.document.chapters[i].estimatedCharacterCount);
      }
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
      expect(sha256.convert(await source.readAsBytes()).toString(), digest);
      final report = {
        'passed': true,
        'sourceDigest': digest,
        'sourceBytes': bytes.length,
        'chapters': count,
        'canonicalCharacters': totalCharacters,
        'chapterFileBytesTotal': totalBytes,
        'largestChapterFileBytes': maxBytes,
        'headerDocumentBytes': codec.encode(index.document).length,
        'headerRetainsBodyOrResources': false,
        'randomReadIndices': reads,
        'footnotes': index.footnotes.fold(
          0,
          (sum, notes) => sum + notes.length,
        ),
        'canonicalRoundtripAllChapters': true,
        'sourceUnchanged': true,
        'scope': 'Incremental chapter output primitive; production storage/session still whole-book. Source ZIP and source HTML are still held by the parser.',
      };
      await File('${root.path}/report.json')
          .writeAsString(const JsonEncoder.withIndent('  ').convert(report));
    },
  );
}
