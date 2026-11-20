import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/converted_flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

// 仅验证前一阶段生成的自建样本；显式运行，不进入默认测试或产品导入入口。
Iterable<FlowBlock> allBlocks(Iterable<FlowBlock> blocks) sync* {
  for (final block in blocks) {
    yield block;
    yield* allBlocks(block.children);
  }
}

void main() {
  final location = Platform.environment['FBOOKS_CALIBRE_INPUT_REPORT'];
  if (location == null) {
    throw ArgumentError(
      'Set FBOOKS_CALIBRE_INPUT_REPORT to the probe report.json',
    );
  }
  final source = File(location);
  final report = jsonDecode(source.readAsStringSync()) as Map<String, dynamic>;
  final results = <Map<String, Object?>>[];
  for (final sample
      in (report['samples'] as List).cast<Map<String, dynamic>>()) {
    test(
      '${sample['format']} output becomes an encoded internal document',
      () async {
        expect(report['passed'], isTrue);
        final original = File.fromUri(
          source.parent.uri.resolve(sample['source'] as String),
        );
        expect(
          sha256.convert(await original.readAsBytes()).toString(),
          sample['source_digest'],
        );
        final output = File.fromUri(
          source.parent.uri.resolve(sample['output'] as String),
        );
        final converted = await EpubFlowConverter().convert(
          await output.readAsBytes(),
        );
        final book = await converted.book.snapshot(
          'calibre-${sample['format']}',
        );
        final codec = FlowDocumentCodec();
        final bytes = codec.encode(book.document);
        final restored = codec.decode(bytes);
        expect(codec.encode(restored), bytes);
        final blocks = allBlocks(
          restored.chapters.expand((chapter) => chapter.blocks),
        ).toList();
        final tables = blocks
            .where((block) => block.kind == FlowBlockKind.table)
            .length;
        if (sample['format'] != 'rtf') {
          expect(tables, greaterThan(0), reason: 'Retain table semantics');
        }
        expect(
          blocks
              .expand((block) => block.inlines)
              .any(
                (inline) =>
                    inline.text.contains('bold') &&
                    (inline.strong || (inline.fontWeight ?? 400) >= 700),
              ),
          isTrue,
          reason: 'Retain bold text',
        );
        final text = restored.chapters
            .map((chapter) => FlowTextIndex(chapter).text)
            .join();
        final positions = <int>[];
        for (final marker
            in (sample['expected_markers'] as List).cast<String>()) {
          expect(marker.allMatches(text), hasLength(1), reason: marker);
          positions.add(text.indexOf(marker));
        }
        expect([...positions]..sort(), positions, reason: 'Source text order');
        final reader = ConvertedFlowReadingSession(book);
        for (final chapter in restored.chapters) {
          expect(chapter.transitionalHtml, isNull);
          final index = FlowTextIndex(chapter);
          final before = FlowTextIndex(book.document.chapters[chapter.index]);
          final range = before.range(0, before.text.length.clamp(0, 5));
          expect(index.validate(range), TextRangeStatus.resolved);
          final search = await reader.loadSearchChapter(chapter.index);
          expect(FlowTextIndex(search).revision, index.revision);
        }
        await reader.close();
        expect(
          sha256.convert(await original.readAsBytes()).toString(),
          sample['source_digest'],
        );
        results.add({
          'format': sample['format'],
          'chapters': restored.chapters.length,
          'canonical_characters': text.length,
          'encoded_bytes': bytes.length,
          'tables': tables,
          'source_unchanged': true,
          'notices': {
            for (final entry in converted.notices.entries)
              entry.key: entry.value.map((notice) => notice.name).toList(),
          },
        });
      },
    );
  }
  tearDownAll(() async {
    await File.fromUri(source.parent.uri.resolve('semantic-report.json'))
        .writeAsString(
          const JsonEncoder.withIndent('  ').convert({
            'engine': report['engine'],
            'samples': results,
            'passed':
                results.length == (report['samples'] as List).length &&
                report['passed'] == true,
          }),
        );
  });
}
