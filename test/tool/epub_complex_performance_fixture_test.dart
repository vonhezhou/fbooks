import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/converting_flow_reading_session.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final profile in [
    (
      file: 'complex-reading.epub',
      hash: '5bbec4dde4851d4a3993c0b54e275e917bd16ca825cfed5486304a62c3a52334',
      unique: 1,
      width: 64,
      height: 32,
      revision: '182148-a710746f-7e9bafa5',
      table9Start: 52435,
      table11Start: 63814,
    ),
    (
      file: 'complex-reading-images.epub',
      hash: '7b98dff356241bf307e46fdaf3f5167accba5ed015fe560dcfdd57b464a3b540',
      unique: 32,
      width: 2048,
      height: 1024,
      revision: '182148-a710746f-7e9bafa5',
      table9Start: 52435,
      table11Start: 63814,
    ),
    (
      file: 'complex-reading-images-paged.epub',
      hash: '0b3175b9a5790f4d51ba455f235745b4a13946b95f6d56fabf091c975ad04ddd',
      unique: 32,
      width: 2048,
      height: 1024,
      revision: '182148-cb040033-4838aae5',
      table9Start: 51101,
      table11Start: 62478,
    ),
  ]) {
    test(
      'complex windows retain structures, resources and legacy identity ${profile.file}',
      () async {
        final f = File('test/fixtures/epub/${profile.file}').absolute;
        final digest = sha256.convert(await f.readAsBytes()).toString();
        expect(digest, profile.hash);
        final p = Publication(
          id: 'complex-performance',
          title: 'Synthetic complex performance',
          format: PublicationFormat.epub,
          source: const LibrarySource(
            id: 'local',
            name: 'Local',
            kind: LibrarySourceKind.local,
          ),
          assets: [
            PublicationAsset(
              id: 'source',
              publicationId: 'complex-performance',
              kind: PublicationAssetKind.localFile,
              location: f.uri,
            ),
          ],
        );
        final old = await LocalFlowReadingSessionFactory().open(p);
        late FlowTextIndex source;
        try {
          source = FlowTextIndex(
            await (old as FlowSearchReadingSession).loadSearchChapter(0),
          );
        } finally {
          await old.close();
        }
        // 冻结分页场景前先独立核对表格起点，避免依赖当前页面布局反推规范坐标。
        for (final (start, prefix) in [
          (profile.table9Start, 'Cell9-0-0.'),
          (profile.table11Start, 'Cell11-0-0.'),
        ]) {
          expect(source.text.substring(start), startsWith(prefix));
        }
        if (profile.file == 'complex-reading-images-paged.epub') {
          expect(source.text.substring(8), startsWith('Cell0-0-0.'));
        }
        expect(source.text.length, greaterThan(32768));
        final scratch = await Directory.systemTemp.createTemp(
          'fbooks-window-perf-identity-',
        );
        addTearDown(() => scratch.delete(recursive: true));
        final converted = await LocalEpubFlowConversion(
          LocalFlowConversionArtifacts(scratch),
        ).convertChapters(p);
        try {
          final body = await converted.reader.loadChapter(0);
          expect(FlowTextIndex(body).text, source.text);
          final reader = converted.reader as FlowChapterWindowReader;
          final index = reader.chapterWindows(0)!;
          expect(index.ends.length, 7);
          expect(index.characterCount, source.text.length);
          final pieces = <FlowChapter>[];
          for (var i = 0; i < index.ends.length; i++) {
            final window = await reader.loadWindow(0, i);
            expect(window.end - window.start, lessThanOrEqualTo(32768));
            expect(window.end, greaterThan(window.start));
            expect(window.content.blocks.length, i == 6 ? 2 : 5);
            pieces.add(window.content);
          }
          expect(pieces.map((p) => p.text).join('\n'), body.text);
          expect(
            pieces.expand((p) => p.blocks).map((b) => b.text),
            body.blocks.map((b) => b.text),
          );
          final imageDigests = <String>{};
          void image(Uint8List bytes) {
            imageDigests.add(sha256.convert(bytes).toString());
            final header = ByteData.sublistView(bytes);
            expect(header.getUint32(16), profile.width);
            expect(header.getUint32(20), profile.height);
          }

          var tables = 0;
          var images = 0;
          void visit(FlowBlock b) {
            if (b.kind == FlowBlockKind.table) tables++;
            if (b.kind == FlowBlockKind.image) {
              images++;
              image(b.imageBytes!);
            }
            for (final r in b.inlines) {
              if (r.isImage) {
                images++;
                image(r.imageBytes!);
              }
              if (r.isTable) tables++;
            }
            for (final c in b.children) {
              visit(c);
            }
          }

          for (final b in body.blocks) {
            visit(b);
          }
          expect(tables, 32);
          expect(images, 32);
          expect(imageDigests.length, profile.unique);
          final saved = TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            textRange: source.range(20, 20),
          );
          final formal = await ConvertingFlowReadingSessionFactory(
            legacy: LocalFlowReadingSessionFactory(),
            converter: () async =>
                LocalEpubFlowConversion(LocalFlowConversionArtifacts(scratch)),
            loadRecords: (_) async => FlowReadingCompatibilityRecords(
              progress: ReadingProgress(
                publicationId: p.id,
                locator: saved,
                updatedAt: DateTime.utc(2026, 11, 25),
              ),
            ),
            registerFont: (_) async {},
          ).open(p);
          try {
            expect(
              (formal as FlowCompatibilityReadingSession).compatibilityReason,
              isNull,
            );
          } finally {
            await formal.close();
          }
          expect(source.text.length, 182148);
          expect(source.revision, profile.revision);
          expect(source.text.indexOf('Cell9-0-0.'), profile.table9Start);
          expect(body.blocks.length, 32);
          expect(
            body.blocks.every(
              (b) =>
                  b.kind == FlowBlockKind.group &&
                  b.children.length > 1 &&
                  b.decoration != null,
            ),
            isTrue,
          );
        } finally {
          await converted.reader.close();
        }
      },
    );
  }
}
