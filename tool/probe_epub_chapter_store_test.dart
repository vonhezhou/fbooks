// 显式本地正式分章仓储验收；正文与原件仅留在指定隔离目录。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/converting_flow_reading_session.dart';
import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final input = Platform.environment['FBOOKS_CHAPTER_SAMPLE'];
  final output = Platform.environment['FBOOKS_CHAPTER_OUTPUT'];
  if (input == null || output == null) {
    throw ArgumentError('Explicit sample and new output directory required');
  }
  test(
    'real EPUB chapter repository, formal identity and fresh-session recovery',
    () async {
      final root = Directory(output);
      if (root.existsSync()) {
        throw ArgumentError('Output directory must not exist');
      }
      await root.create(recursive: true);
      final source = File(input);
      final original = sha256.convert(await source.readAsBytes()).toString();
      final publication = Publication(
        id: 'chapter-probe',
        title: 'Chapter probe',
        format: PublicationFormat.epub,
        source: const LibrarySource(
          id: 'probe',
          name: 'Probe',
          kind: LibrarySourceKind.local,
        ),
        assets: [
          PublicationAsset(
            id: 'source',
            publicationId: 'chapter-probe',
            kind: PublicationAssetKind.localFile,
            location: source.uri,
          ),
        ],
      );
      final cache = Directory('${root.path}/cache');
      final store = LocalFlowConversionArtifacts(cache);
      final service = LocalEpubFlowConversion(store);
      final clock = Stopwatch()..start();
      final artifact = await service.convertChapters(publication);
      final firstMs = clock.elapsedMilliseconds;
      var characters = 0;
      var longest = 0;
      final headers = artifact.result.index.document.chapters;
      try {
        expect(
          headers.every(
            (c) =>
                c.text.isEmpty && c.blocks.isEmpty && c.embeddedFonts.isEmpty,
          ),
          isTrue,
        );
        for (var i = 0; i < headers.length; i++) {
          final chapter = await artifact.reader.loadChapter(i);
          final index = FlowTextIndex(chapter);
          characters += index.text.length;
          if (headers[i].estimatedCharacterCount! >
              headers[longest].estimatedCharacterCount!) {
            longest = i;
          }
          expect(
            sha256.convert(utf8.encode(index.text)).toString(),
            artifact.result.index.canonicalTextDigests[i],
          );
        }
      } finally {
        await artifact.reader.close();
      }
      final old = await LocalFlowReadingSessionFactory().open(publication);
      late TextOffsetLocator saved;
      try {
        final chapter = await (old as FlowSearchReadingSession)
            .loadSearchChapter(longest);
        final index = FlowTextIndex(chapter);
        final start = index.text.length ~/ 2;
        saved = TextOffsetLocator(
          chapterIndex: longest,
          chapterId: chapter.sourceKey,
          offset: 0,
          textRange: index.range(start, start + 12),
        );
      } finally {
        await old.close();
      }
      final progress = ReadingProgress(
        publicationId: publication.id,
        locator: saved,
        updatedAt: DateTime.utc(2026, 11, 23),
      );
      final readonly = LocalEpubFlowConversion(
        LocalFlowConversionArtifacts(
          cache,
          write: (_, _) async => throw const FileSystemException(
            'Cache recovery must not publish',
          ),
        ),
      );
      Future<FlowReadingSession> open() => ConvertingFlowReadingSessionFactory(
        legacy: LocalFlowReadingSessionFactory(),
        converter: () async => readonly,
        loadRecords: (_) async =>
            FlowReadingCompatibilityRecords(progress: progress),
        registerFont: (_) async {},
      ).open(publication);
      final openTimes = <int>[];
      final revisions = <String>[];
      for (var run = 0; run < 2; run++) {
        clock.reset();
        final session = await open();
        openTimes.add(clock.elapsedMilliseconds);
        try {
          expect(
            (session as FlowCompatibilityReadingSession).compatibilityReason,
            isNull,
          );
          expect(
            session.document.chapters.every(
              (c) => c.text.isEmpty && c.blocks.isEmpty,
            ),
            isTrue,
          );
          expect(
            await FlowConversionCacheGuard(cache).maintain(() async {}),
            isFalse,
          );
          final chapter = await session.loadChapter(longest);
          final index = FlowTextIndex(chapter);
          expect(chapter.hasTransitionalHtml, isFalse);
          expect(chapter.sourceKey, saved.chapterId);
          expect(index.validate(saved.textRange!), TextRangeStatus.resolved);
          revisions.add(index.revision);
          for (final i in {headers.length - 1, 0, headers.length ~/ 2}) {
            final read = FlowTextIndex(await session.loadChapter(i));
            expect(
              sha256.convert(utf8.encode(read.text)).toString(),
              artifact.result.index.canonicalTextDigests[i],
            );
          }
        } finally {
          await session.close();
        }
        expect(
          await FlowConversionCacheGuard(cache).maintain(() async {}),
          isTrue,
        );
      }
      expect(revisions.first, revisions.last);
      expect(sha256.convert(await source.readAsBytes()).toString(), original);
      var chapterBytes = 0;
      var resourceBytes = 0;
      var resources = 0;
      var wholeDocuments = 0;
      await for (final file in cache.list(recursive: true)) {
        if (file is! File) continue;
        if (file.path.contains('/chapters/')) {
          chapterBytes += await file.length();
        }
        if (file.path.contains('/resources/')) {
          resourceBytes += await file.length();
          resources++;
        }
        if (file.path.endsWith('/document.json')) wholeDocuments++;
      }
      expect(wholeDocuments, 0);
      final report = {
        'passed': true,
        'sourceDigest': original,
        'sourceBytes': await source.length(),
        'chapterConverterVersion': artifact.key.converterVersion,
        'chapters': headers.length,
        'canonicalCharacters': characters,
        'longestChapter': longest,
        'chapterBytes': chapterBytes,
        'resourceBytes': resourceBytes,
        'resources': resources,
        'wholeDocumentFiles': wholeDocuments,
        'firstPrepareMs': firstMs,
        'formalCacheOpenMs': openTimes,
        'lightweightFormalIndex': true,
        'allChaptersCanonicalRoundtrip': true,
        'oldLocatorAndFreshSessionRecovery': true,
        'lifetimeLeaseProtectionAndRelease': true,
        'sourceUnchanged': true,
        'limits': 'Host filesystem and fresh sessions, not fresh OS processes or mobile performance. Font registration is stubbed; source ZIP/HTML still retained. Complete compatibility text is compared in chapter pairs; no total peak-memory claim.',
      };
      await File('${root.path}/report.json')
          .writeAsString(const JsonEncoder.withIndent('  ').convert(report));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
