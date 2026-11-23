import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/converting_flow_reading_session.dart';
import 'package:fbooks/data/reader/epub_flow_compatibility.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:flutter_test/flutter_test.dart';

// 旧整书接口保留为独立回归对照；正式分章接口由 companion 探针验证。
class _WholeBookConverter implements FlowPublicationConverter {
  _WholeBookConverter(this.delegate);
  final FlowPublicationConverter delegate;
  @override
  Future<FlowConversionArtifact> convert(
    Publication publication, {
    bool Function()? isCancelled,
  }) => delegate.convert(publication, isCancelled: isCancelled);
}

String canonicalDigest(FlowDocument document) => sha256
    .convert(
      utf8.encode(
        document.chapters
            .map(
              (chapter) =>
                  '${chapter.sourceKey}:${sha256.convert(utf8.encode(FlowTextIndex(chapter).text))}',
            )
            .join('\n'),
      ),
    )
    .toString();

// 显式运行的公开 EPUB 样本探针；不下载资源、不读取默认书库，也不输出正文。
void main() {
  final location = Platform.environment['FBOOKS_EPUB_CORPUS'];
  if (location == null) {
    throw ArgumentError('Set FBOOKS_EPUB_CORPUS to the sample directory');
  }
  final root = Directory(location);
  final files =
      root
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.epub'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  if (files.isEmpty) throw ArgumentError('No EPUB samples found');
  final results = <Map<String, Object?>>[];
  for (final file in files) {
    final name = file.uri.pathSegments.last;
    test('public EPUB conversion and formal compatibility: $name', () async {
      final cache = await Directory.systemTemp.createTemp(
        'fbooks-epub-corpus-cache-',
      );
      addTearDown(() => cache.delete(recursive: true));
      final digest = sha256.convert(await file.readAsBytes()).toString();
      final row = <String, Object?>{
        'sample': name,
        'source_bytes': await file.length(),
        'source_digest': digest,
      };
      results.add(row);
      final publication = Publication(
        id: 'corpus-$name',
        title: 'Corpus sample',
        format: PublicationFormat.epub,
        source: const LibrarySource(
          id: 'corpus',
          kind: LibrarySourceKind.local,
          name: 'Corpus',
        ),
        assets: [
          PublicationAsset(
            id: 'source',
            publicationId: 'corpus-$name',
            kind: PublicationAssetKind.localFile,
            location: file.uri,
          ),
        ],
      );
      final service = LocalEpubFlowConversion(
        LocalFlowConversionArtifacts(cache),
      );
      var stage = 'prepare';
      FlowReadingSession? session;
      try {
        final clock = Stopwatch()..start();
        final artifact = await service.convert(publication);
        row['first_prepare_ms'] = clock.elapsedMilliseconds;
        row['converted_chapters'] = artifact.book.document.chapters.length;
        row['canonical_characters'] = artifact.book.document.chapters.fold<int>(
          0,
          (count, chapter) => count + FlowTextIndex(chapter).text.length,
        );
        row['unavailable_resources'] = artifact.unavailableResources.toList()
          ..sort();
        expect(
          artifact.book.document.chapters.any(
            (chapter) => chapter.hasTransitionalHtml,
          ),
          isFalse,
        );
        final fingerprint = canonicalDigest(artifact.book.document);
        stage = 'cache';
        final reader = LocalEpubFlowConversion(
          LocalFlowConversionArtifacts(
            cache,
            write: (_, _) async =>
                throw const FileSystemException('Cache hit must not write'),
          ),
        );
        clock.reset();
        final cached = await reader.convert(publication);
        row['cache_read_ms'] = clock.elapsedMilliseconds;
        expect(canonicalDigest(cached.book.document), fingerprint);
        var artifactBytes = 0;
        await for (final entity in cache.list(recursive: true)) {
          if (entity is File && entity.path.endsWith('/document.json')) {
            artifactBytes += await entity.length();
          }
        }
        row['document_bytes'] = artifactBytes;
        final factory = ConvertingFlowReadingSessionFactory(
          legacy: LocalFlowReadingSessionFactory(),
          converter: () async => _WholeBookConverter(reader),
          loadRecords: (_) async => const FlowReadingCompatibilityRecords(),
          registerFont: (_) async {},
        );
        stage = 'formal_open';
        clock.reset();
        session = await factory.open(publication);
        row['formal_open_ms'] = clock.elapsedMilliseconds;
        final reason =
            (session as FlowCompatibilityReadingSession).compatibilityReason;
        row['compatibility_reason'] = reason?.name;
        row['legacy_chapters'] = session.document.chapters.length;
        if (reason == FlowCompatibilityReason.changedDocument) {
          stage = 'compatibility_diagnosis';
          final legacy = FlowDocument(
            publicationId: publication.id,
            chapters: [
              for (var i = 0; i < session.document.chapters.length; i++)
                await (session as FlowSearchReadingSession).loadSearchChapter(
                  i,
                ),
            ],
          );
          final plan = FlowReadingMigrationPlan(
            legacy: legacy,
            target: artifact.book.document,
            chapterAliases: epubFlowChapterAliases(legacy, artifact.book),
          );
          final counts = <String, int>{};
          for (final issue in plan.issues) {
            counts.update(
              issue.kind.name,
              (count) => count + 1,
              ifAbsent: () => 1,
            );
          }
          row['migration_issue_counts'] = counts;
        }
        stage = 'read';
        final chapter = await session.loadChapter(0);
        row['selected_first_uses_html'] = chapter.hasTransitionalHtml;
        if (reason == null) expect(chapter.hasTransitionalHtml, isFalse);
        await session.close();
        session = null;
        stage = 'reopen';
        clock.reset();
        session = await factory.open(publication);
        row['reopen_ms'] = clock.elapsedMilliseconds;
        expect(
          (session as FlowCompatibilityReadingSession).compatibilityReason,
          reason,
        );
        row['status'] = 'passed';
      } catch (error) {
        row['status'] = 'failed';
        row['failed_stage'] = stage;
        row['error_type'] = error.runtimeType.toString();
      } finally {
        await session?.close();
        row['source_unchanged'] =
            sha256.convert(await file.readAsBytes()).toString() == digest;
        // 包含 Flutter 测试运行时与前面样本；不能当作该书或移动端的独立峰值。
        row['process_peak_rss_bytes'] = ProcessInfo.maxRss;
      }
      expect(row['source_unchanged'], isTrue);
      expect(
        row['status'],
        'passed',
        reason:
            '$name failed during ${row['failed_stage']}: ${row['error_type']}',
      );
    });
  }
  tearDownAll(() async {
    await File.fromUri(root.uri.resolve('corpus-report.json')).writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'converter_version': LocalEpubFlowConversion.converterVersion,
        'samples': results,
        'passed':
            results.length == files.length &&
            results.every((row) => row['status'] == 'passed'),
      }),
    );
  });
}
