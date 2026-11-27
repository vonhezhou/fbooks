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
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('independent old identity and formal fifty-window sample', () async {
    final f = File('test/fixtures/epub/million-paragraphs.epub').absolute;
    final digest = sha256.convert(await f.readAsBytes()).toString();
    expect(
      digest,
      'ebad50880d61d5b5ffef694044ecc9256c0bcf439844ba9c5ba6cf33a42564f9',
    );
    final p = Publication(
      id: 'windows-performance',
      title: 'Synthetic window performance',
      format: PublicationFormat.epub,
      source: const LibrarySource(
        id: 'local',
        name: 'Local',
        kind: LibrarySourceKind.local,
      ),
      assets: [
        PublicationAsset(
          id: 'source',
          publicationId: 'windows-performance',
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
    expect(source.text.length, 1599690);
    final scratch = await Directory.systemTemp.createTemp(
      'fbooks-window-perf-identity-',
    );
    addTearDown(() => scratch.delete(recursive: true));
    final converted = await LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(scratch),
    ).convertChapters(p);
    try {
      final dir = (converted.reader as FlowChapterWindowReader).chapterWindows(
        0,
      )!;
      expect(dir.ends.length, 50);
      expect(dir.revision, source.revision);
      final saved = TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        textRange: source.range(63726, 63726),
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
        final projected = (formal as FlowChapterWindowReader).chapterWindows(
          0,
        )!;
        expect(projected.chapterKey, source.chapterKey);
        expect(projected.revision, source.revision);
      } finally {
        await formal.close();
      }
      final window = await (converted.reader as FlowChapterWindowReader)
          .loadWindow(0, dir.windowAt(63726));
      expect(
        FlowTextIndex.window(
          content: window.content,
          chapterKey: source.chapterKey,
          revision: dir.revision,
          start: dir.start(dir.windowAt(63726)),
          chapterLength: dir.characterCount,
        ).validate(source.range(63726, 63726)),
        TextRangeStatus.resolved,
      );
      expect(dir.ends.take(4), [31958, 63926, 95894, 127862]);
      expect(source.chapterKey, 'epub:chapter.xhtml#');
      expect(source.revision, '1599690-46aa3ca3-a5ff2325');
      expect(dir.windowAt(63726), 1);
    } finally {
      await converted.reader.close();
    }
  });
}
