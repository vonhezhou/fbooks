import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/application/reader/flow_annotation_evidence_reader.dart';
import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

class WindowInput
    implements
        FlowReadingSession,
        FlowChapterWindowReader,
        FlowAnnotationEvidenceReadingSession {
  WindowInput(this.chapter)
    : windows = partitionFlowChapter(chapter, targetCharacters: 5);
  final FlowChapter chapter;
  final List<FlowChapterWindow> windows;
  final loaded = <int>[];
  bool closed = false;
  @override
  FlowDocument get document =>
      FlowDocument(publicationId: 'book', chapters: [chapter]);
  @override
  AnnotationSourceIdentity? get annotationSourceIdentity => closed
      ? null
      : AnnotationSourceIdentity(
          scope: 'original-file',
          sha256: List.filled(64, 'a').join(),
        );
  @override
  FlowChapterWindowIndex? chapterWindows(int chapter) => windows.first.index;
  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    loaded.add(window);
    return windows[window];
  }

  @override
  Future<FlowChapter> loadChapter(int index) async =>
      throw StateError('Must not read full long chapter');
  @override
  Future<void> close() async => closed = true;
}

class HintOnlyInput
    implements FlowReadingSession, FlowSourceDigestReadingSession {
  @override
  String get sourceDigest => List.filled(64, 'a').join();
  @override
  FlowDocument get document =>
      const FlowDocument(publicationId: 'book', chapters: []);
  @override
  Future<FlowChapter> loadChapter(int index) async =>
      throw StateError('No proof');
  @override
  Future<void> close() async {}
}

void main() {
  test(
    'cache digest hint alone cannot produce trusted annotation evidence',
    () async {
      expect(
        await FlowAnnotationEvidenceReader(HintOnlyInput()).sourceIdentity(),
        isNull,
      );
    },
  );

  test('strict cross-window quote preserves exact source whitespace without loading the full chapter', () async {
    final blocks = [
      FlowBlock.text([FlowInline(text: 'a part ')]),
      FlowBlock.text([FlowInline(text: 'two  x')]),
      FlowBlock.text([FlowInline(text: ' last')]),
    ];
    final chapter = FlowChapter(
      index: 0,
      sourceKey: 'body',
      title: '',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
    final session = WindowInput(chapter);
    expect(session.windows, hasLength(3));
    final reader = FlowAnnotationEvidenceReader(session);
    final locator = TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
      textRange: FlowTextIndex(chapter).range(2, 10),
    );
    expect(
      await reader.readQuote(locator),
      FlowTextIndex(chapter).textFor(locator.textRange!),
    );
    expect(session.loaded, [0, 1, 2]);
  });

  test('partial window reads reject invalid revision and surrogate half boundaries', () async {
    final blocks = [
      FlowBlock.text([FlowInline(text: '😀abc')]),
      FlowBlock.text([FlowInline(text: 'next')]),
    ];
    final chapter = FlowChapter(
      index: 0,
      sourceKey: 'body',
      title: '',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
    final session = WindowInput(chapter);
    final reader = FlowAnnotationEvidenceReader(session);
    final index = FlowTextIndex(chapter);
    ReadingLocator at(TextRange range) =>
        TextOffsetLocator(chapterIndex: 0, offset: 0, textRange: range);
    expect(await reader.readQuote(at(index.range(0, 2))), '😀');
    expect(session.loaded, [0]);
    expect(await reader.readQuote(at(index.range(1, 2))), isNull);
    expect(await reader.readQuote(at(index.range(0, 1))), isNull);
    expect(
      await reader.readQuote(
        at(
          TextRange(chapterKey: 'body', revision: 'changed', start: 0, end: 2),
        ),
      ),
      isNull,
    );
  });

  test('real TXT capture binds the exact loaded bytes; changed source is rejected on reopen', () async {
    final root = await Directory.systemTemp.createTemp(
      'fbooks-annotation-input-',
    );
    addTearDown(() => root.delete(recursive: true));
    final file = File('${root.path}/book.txt');
    final bytes = [0xef, 0xbb, 0xbf, ...utf8.encode('a part\n😀好文')];
    await file.writeAsBytes(bytes);
    final book = Publication(
      id: 'book',
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
      title: 'Book',
      format: PublicationFormat.text,
      assets: [
        PublicationAsset(
          id: 'asset',
          publicationId: 'book',
          kind: PublicationAssetKind.localFile,
          location: file.uri,
        ),
      ],
    );
    final factory = LocalFlowReadingSessionFactory(registerFont: (_) async {});
    final old = await factory.open(book);
    addTearDown(old.close);
    final oldReader = FlowAnnotationEvidenceReader(old);
    expect(
      (await oldReader.sourceIdentity())!.sha256,
      sha256.convert(bytes).toString(),
    );
    final index = FlowTextIndex(await old.loadChapter(0));
    final locator = TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
      textRange: index.range(0, 5),
    );
    final resolver = AnnotationResolver(
      reader: oldReader,
      codec: const JsonAnnotationAnchorProofCodec(),
    );
    final captured = (await resolver.capture(
      publicationId: 'book',
      locator: locator,
    ))!;
    final annotation = ReadingAnnotation(
      id: 'one',
      publicationId: 'book',
      locator: locator,
      quote: captured.quote,
      anchorProof: captured.anchorProof,
      color: AnnotationColor.yellow,
      note: '',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    await file.writeAsString('apart\n😀好文');
    expect((await resolver.resolve(annotation)).isValid, isTrue);
    final changed = await factory.open(book);
    addTearDown(changed.close);
    final result = await AnnotationResolver(
      reader: FlowAnnotationEvidenceReader(changed),
      codec: const JsonAnnotationAnchorProofCodec(),
    ).resolve(annotation);
    expect(result.reason, AnnotationResolutionReason.changedSource);
    await old.close();
    expect(
      (await resolver.resolve(annotation)).reason,
      AnnotationResolutionReason.sourceUnavailable,
    );
  });
}
