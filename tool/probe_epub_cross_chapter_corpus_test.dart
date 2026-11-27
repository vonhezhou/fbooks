// 公开多章 EPUB 的跨章批注契约；原件只读，数据库和转换缓存均隔离。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/reader/flow_annotation_parts.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/reader/converting_flow_reading_session.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final location = Platform.environment['FBOOKS_EPUB_CORPUS'];
  final output = Platform.environment['FBOOKS_CROSS_CHAPTER_REPORT'];
  if (location == null || output == null) {
    throw ArgumentError('Explicit corpus directory and report path required');
  }
  const samples = [
    'accessible_epub_3.epub',
    'childrens-literature.epub',
    'moby-dick.epub',
  ];
  final rows = <Map<String, Object?>>[];
  for (final sample in samples) {
    test(
      'real cross-chapter record, cold database and stale second range: $sample',
      () async {
        final file = File('$location/$sample');
        final digest = sha256.convert(await file.readAsBytes()).toString();
        final scratch = await Directory.systemTemp.createTemp(
          'fbooks-cross-corpus-',
        );
        addTearDown(() => scratch.delete(recursive: true));
        final publication = Publication(
          id: 'cross-$sample',
          title: 'Cross chapter corpus',
          format: PublicationFormat.epub,
          source: const LibrarySource(
            id: 'probe',
            name: 'Probe',
            kind: LibrarySourceKind.local,
          ),
          assets: [
            PublicationAsset(
              id: 'source',
              publicationId: 'cross-$sample',
              kind: PublicationAssetKind.localFile,
              location: file.uri,
            ),
          ],
        );
        final row = <String, Object?>{'sample': sample, 'sourceSha256': digest};
        rows.add(row);
        final legacy = LocalFlowReadingSessionFactory();
        final old = await legacy.open(publication);
        final chapters = <FlowChapter>[];
        try {
          for (
            var chapter = 0;
            chapter < old.document.chapters.length && chapters.length < 2;
            chapter++
          ) {
            final content = await (old as FlowSearchReadingSession)
                .loadSearchChapter(chapter);
            if (FlowTextIndex(content).text.isNotEmpty) chapters.add(content);
          }
          row['chapterCount'] = old.document.chapters.length;
        } finally {
          await old.close();
        }
        expect(chapters, hasLength(2));
        final first = FlowTextIndex(chapters.first);
        final second = FlowTextIndex(chapters.last);
        final firstRange = first.range(
          first.end - (first.end < 20 ? first.end : 20),
          first.end,
        );
        final secondRange = second.range(0, second.end < 20 ? second.end : 20);
        final locator = TextMultiChapterLocator([
          TextOffsetLocator(
            chapterIndex: chapters.first.index,
            offset: 0,
            chapterId: first.chapterKey,
            textRange: firstRange,
          ),
          TextOffsetLocator(
            chapterIndex: chapters.last.index,
            offset: 0,
            chapterId: second.chapterKey,
            textRange: secondRange,
          ),
        ]);
        final time = DateTime.utc(2026, 11, 25);
        final annotation = ReadingAnnotation(
          id: 'one-cross-chapter',
          publicationId: publication.id,
          locator: locator,
          quote: '${first.textFor(firstRange)}\n${second.textFor(secondRange)}',
          color: AnnotationColor.blue,
          note: 'One note',
          createdAt: time,
          updatedAt: time,
        );
        final encoded = ReadingLocatorCodec.encode(locator);
        final dbFile = File('${scratch.path}/library.sqlite');
        var database = LocalDatabase.forTesting(NativeDatabase(dbFile));
        try {
          await DriftPublicationRepository(database).save(publication);
          await DriftReadingAnnotationRepository(database).save(annotation);
          final artifacts = Directory('${scratch.path}/artifacts');
          ConvertingFlowReadingSessionFactory factory({
            bool readOnly = false,
            bool stale = false,
          }) => ConvertingFlowReadingSessionFactory(
            legacy: legacy,
            converter: () async => LocalEpubFlowConversion(
              LocalFlowConversionArtifacts(
                artifacts,
                write: readOnly
                    ? (_, _) async => throw const FileSystemException(
                        'Published cache must be read-only',
                      )
                    : null,
              ),
            ),
            loadRecords: (_) async {
              final stored = (await DriftReadingAnnotationRepository(
                database,
              ).list(publication.id)).single;
              if (!stale) {
                return FlowReadingCompatibilityRecords(annotations: [stored]);
              }
              final invalid = ReadingAnnotation(
                id: stored.id,
                publicationId: stored.publicationId,
                quote: stored.quote,
                color: stored.color,
                note: stored.note,
                createdAt: stored.createdAt,
                updatedAt: stored.updatedAt,
                locator: TextMultiChapterLocator([
                  locator.ranges.first,
                  TextOffsetLocator(
                    chapterIndex: chapters.last.index,
                    offset: 0,
                    chapterId: second.chapterKey,
                    textRange: TextRange(
                      chapterKey: second.chapterKey,
                      revision: 'stale-second-source',
                      start: secondRange.start,
                      end: secondRange.end,
                    ),
                  ),
                ]),
              );
              return FlowReadingCompatibilityRecords(annotations: [invalid]);
            },
            registerFont: (_) async {},
          );
          Future<void> verify(FlowReadingSession session) async {
            try {
              expect(
                (session as FlowCompatibilityReadingSession)
                    .compatibilityReason,
                isNull,
              );
              final parts = flowAnnotationParts(annotation)!;
              for (final part in parts) {
                final content = await session.loadChapter(
                  part.locator.chapterIndex,
                );
                final index = FlowTextIndex(content);
                expect(content.hasTransitionalHtml, isFalse);
                expect(
                  index.validate(part.locator.textRange!),
                  TextRangeStatus.resolved,
                );
                expect(
                  FlowTextIndex.normalize(
                    index.textFor(part.locator.textRange!)!,
                  ),
                  part.quote,
                );
              }
            } finally {
              await session.close();
            }
          }

          await verify(await factory().open(publication));
          row['formalPreflight'] = true;
          await database.close();
          database = LocalDatabase.forTesting(NativeDatabase(dbFile));
          final recovered = (await DriftReadingAnnotationRepository(
            database,
          ).list(publication.id)).single;
          expect(recovered.id, annotation.id);
          expect(recovered.quote, annotation.quote);
          expect(recovered.note, annotation.note);
          expect(recovered.color, annotation.color);
          expect(recovered.createdAt.toUtc(), time);
          expect(recovered.updatedAt.toUtc(), time);
          expect(
            ReadingLocatorCodec.encode(recovered.locator).value,
            encoded.value,
          );
          await verify(await factory(readOnly: true).open(publication));
          row['coldDatabaseAndReadOnlyCache'] = true;
          final rejected = await factory(
            readOnly: true,
            stale: true,
          ).open(publication);
          try {
            expect(
              (rejected as FlowCompatibilityReadingSession).compatibilityReason,
              FlowCompatibilityReason.unsupportedRecords,
            );
          } finally {
            await rejected.close();
          }
          final retained = (await DriftReadingAnnotationRepository(
            database,
          ).list(publication.id)).single;
          expect(
            ReadingLocatorCodec.encode(retained.locator).value,
            encoded.value,
          );
          row['staleSecondRangeRejectedWithoutWrite'] = true;
          row['sourceRanges'] = jsonDecode(encoded.value);
        } finally {
          await database.close();
        }
        expect(sha256.convert(await file.readAsBytes()).toString(), digest);
        row['sourceUnchanged'] = true;
        row['passed'] = true;
      },
    );
  }
  tearDownAll(() async {
    await File(output).writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'samples': rows,
        'passed':
            rows.length == samples.length &&
            rows.every((row) => row['passed'] == true),
        'limits': 'Host filesystem and fresh sessions. Font registration is stubbed; no gesture or performance claim.',
      }),
    );
  });
}
