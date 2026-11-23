// 分章正式路径的公开 EPUB 验收；旧整书接口另由 probe_epub_corpus_test.dart 保留回归。
import 'dart:convert';
import 'dart:io';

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
import 'package:flutter_test/flutter_test.dart';

void main() {
  final location = Platform.environment['FBOOKS_EPUB_CORPUS'];
  if (location == null) {
    throw ArgumentError('Explicit corpus directory required');
  }
  final root = Directory(location);
  final files =
      root
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.epub'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  if (files.isEmpty) throw ArgumentError('No samples');
  final results = <Map<String, Object?>>[];
  for (final file in files) {
    test(
      'public chapter snapshot and formal recovery: ${file.uri.pathSegments.last}',
      () async {
        final cache = await Directory.systemTemp.createTemp(
          'fbooks-chapter-corpus-',
        );
        addTearDown(() => cache.delete(recursive: true));
        final digest = sha256.convert(await file.readAsBytes()).toString();
        final publication = Publication(
          id: 'corpus-${file.uri.pathSegments.last}',
          title: 'Corpus sample',
          format: PublicationFormat.epub,
          source: const LibrarySource(
            id: 'probe',
            name: 'Probe',
            kind: LibrarySourceKind.local,
          ),
          assets: [
            PublicationAsset(
              id: 'source',
              publicationId: 'corpus-${file.uri.pathSegments.last}',
              kind: PublicationAssetKind.localFile,
              location: file.uri,
            ),
          ],
        );
        final row = <String, Object?>{
          'sample': file.uri.pathSegments.last,
          'sourceDigest': digest,
        };
        results.add(row);
        final clock = Stopwatch()..start();
        final service = LocalEpubFlowConversion(
          LocalFlowConversionArtifacts(cache),
        );
        final artifact = await service.convertChapters(publication);
        row['firstPrepareMs'] = clock.elapsedMilliseconds;
        final index = artifact.result.index;
        row['chapters'] = index.document.chapters.length;
        row['canonicalCharacters'] = index.document.chapters.fold<int>(
          0,
          (sum, c) => sum + c.estimatedCharacterCount!,
        );
        try {
          expect(
            index.document.chapters.every(
              (c) =>
                  c.text.isEmpty && c.blocks.isEmpty && c.embeddedFonts.isEmpty,
            ),
            isTrue,
          );
          for (var i = 0; i < index.document.chapters.length; i++) {
            final chapter = await artifact.reader.loadChapter(i);
            expect(
              sha256
                  .convert(utf8.encode(FlowTextIndex(chapter).text))
                  .toString(),
              index.canonicalTextDigests[i],
            );
          }
        } finally {
          await artifact.reader.close();
        }
        final readOnly = LocalEpubFlowConversion(
          LocalFlowConversionArtifacts(
            cache,
            write: (_, _) async => throw const FileSystemException(
              'Cache recovery must not write',
            ),
          ),
        );
        final factory = ConvertingFlowReadingSessionFactory(
          legacy: LocalFlowReadingSessionFactory(),
          converter: () async => readOnly,
          loadRecords: (_) async => const FlowReadingCompatibilityRecords(),
          registerFont: (_) async {},
        );
        final times = <int>[];
        for (var run = 0; run < 2; run++) {
          clock.reset();
          final session = await factory.open(publication);
          times.add(clock.elapsedMilliseconds);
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
            for (final i in {0, index.document.chapters.length - 1}) {
              final chapter = await session.loadChapter(i);
              expect(chapter.hasTransitionalHtml, isFalse);
              expect(
                sha256
                    .convert(utf8.encode(FlowTextIndex(chapter).text))
                    .toString(),
                index.canonicalTextDigests[i],
              );
            }
          } finally {
            await session.close();
          }
        }
        row['formalCacheOpenMs'] = times;
        row['sourceUnchanged'] =
            sha256.convert(await file.readAsBytes()).toString() == digest;
        expect(row['sourceUnchanged'], isTrue);
        row['passed'] = true;
      },
    );
  }
  tearDownAll(() async {
    await File('${root.path}/chapter-corpus-report.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'chapterConverterVersion':
            LocalEpubFlowConversion.chapterConverterVersion,
        'samples': results,
        'passed':
            results.length == files.length &&
            results.every((r) => r['passed'] == true),
        'limits': 'Host filesystem and fresh sessions only; font registration is stubbed. No mobile performance claim.',
      }),
    );
  });
}
