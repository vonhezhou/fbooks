import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/application/reader/flow_annotation_evidence_reader.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';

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
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';
import '../../support/epub_obfuscated_font_fixture.dart';
import '../../support/minimal_font_fixture.dart';
import '../../support/media_overlay_fixture.dart';

class _ObserveLegacy implements FlowReadingSessionFactory {
  FlowReadingSession Function(FlowReadingSession)? decorate;
  final opened = <FlowReadingSession>[];
  @override
  Future<FlowReadingSession> open(Publication publication) async {
    final session = await LocalFlowReadingSessionFactory().open(publication);
    opened.add(session);
    return decorate?.call(session) ?? session;
  }
}

Uint8List _boundedChapterFixture({
  bool longFirst = false,
  int chapterCount = 5,
  int? charactersPerChapter,
}) {
  final files = <String, String>{
    'mimetype': 'application/epub+zip',
    'META-INF/container.xml': '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
    'OPS/book.opf':
        '''<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">four</dc:identifier><dc:title>Four</dc:title><dc:language>en</dc:language></metadata><manifest><item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/>${List.generate(chapterCount, (i) => '<item id="c$i" href="$i.xhtml" media-type="application/xhtml+xml"/>').join()}</manifest><spine toc="toc">${List.generate(chapterCount, (i) => '<itemref idref="c$i"/>').join()}</spine></package>''',
    'OPS/toc.ncx':
        '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>Four</text></docTitle><navMap>${List.generate(chapterCount, (i) => '<navPoint id="c$i" playOrder="${i + 1}"><navLabel><text>Chapter $i</text></navLabel><content src="$i.xhtml"/></navPoint>').join()}</navMap></ncx>',
    for (var i = 0; i < chapterCount; i++)
      'OPS/$i.xhtml':
          '<html><body><p>${longFirst && i == 0
              ? '正文' * 17000
              : charactersPerChapter == null
              ? 'Chapter $i text'
              : '字' * charactersPerChapter}</p></body></html>',
  };
  final archive = Archive();
  for (final entry in files.entries) {
    final bytes = utf8.encode(entry.value);
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

class _Converter implements FlowPublicationConverter {
  _Converter(this.run);
  final Future<FlowConversionArtifact> Function(bool Function()?) run;
  @override
  Future<FlowConversionArtifact> convert(
    Publication publication, {
    bool Function()? isCancelled,
  }) => run(isCancelled);
}

void main() {
  late Directory directory;
  late File source;
  late Publication publication;
  late LocalEpubFlowConversion converter;
  late _ObserveLegacy legacy;
  var records = const FlowReadingCompatibilityRecords();

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fbooks-selected-flow-');
    source = File('${directory.path}/original.epub');
    await source.writeAsBytes(
      epubConversionFixture(
        first:
            '<html><body><p id="first">First 中文 <strong>bold</strong></p>'
            '<p><a href="b.xhtml#target">Next</a></p></body></html>',
      ),
    );
    publication = Publication(
      id: 'book',
      title: 'Original title',
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
      format: PublicationFormat.epub,
      assets: [
        PublicationAsset(
          id: 'asset',
          publicationId: 'book',
          kind: PublicationAssetKind.localFile,
          location: source.uri,
        ),
      ],
    );
    converter = LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(Directory('${directory.path}/cache')),
    );
    legacy = _ObserveLegacy();
    records = const FlowReadingCompatibilityRecords();
    addTearDown(() async {
      for (final session in legacy.opened) {
        await session.close();
      }
      await directory.delete(recursive: true);
    });
  });

  ConvertingFlowReadingSessionFactory factory({
    FlowPublicationConverter? conversion,
    Future<FlowReadingCompatibilityRecords> Function(String)? loadRecords,
    Future<void> Function(FlowEmbeddedFont)? registerFont,
  }) => ConvertingFlowReadingSessionFactory(
    legacy: legacy,
    converter: () async => conversion ?? converter,
    loadRecords: loadRecords ?? (_) async => records,
    registerFont: registerFont,
  );

  test('converted EPUB annotation proof follows the verified raw input and rejects whitespace-only source changes on reopen', () async {
    final selected = await factory().open(publication);
    addTearDown(selected.close);
    final identity = (selected as FlowAnnotationEvidenceReadingSession).annotationSourceIdentity!;
    expect(identity.sha256, (await sha256.bind(source.openRead()).first).toString());
    final chapter = await selected.loadChapter(0);
    final index = FlowTextIndex(chapter);
    final locator = TextOffsetLocator(chapterIndex: 0, offset: 0, textRange: index.range(0, 7));
    final resolver = AnnotationResolver(reader: FlowAnnotationEvidenceReader(selected), codec: const JsonAnnotationAnchorProofCodec());
    final captured = (await resolver.capture(publicationId: publication.id, locator: locator))!;
    final now = DateTime.utc(2026);
    final annotation = ReadingAnnotation(id: 'proof', publicationId: publication.id, locator: locator, quote: captured.quote, anchorProof: captured.anchorProof, color: AnnotationColor.yellow, note: '', createdAt: now, updatedAt: now);
    expect((await resolver.resolve(annotation)).isValid, isTrue);
    await source.writeAsBytes(epubConversionFixture(first: '<html><body><p id="first">First中文 <strong>bold</strong></p><p><a href="b.xhtml#target">Next</a></p></body></html>'));
    expect((await resolver.resolve(annotation)).isValid, isTrue);
    final reopened = await factory().open(publication);
    addTearDown(reopened.close);
    expect(FlowTextIndex(await reopened.loadChapter(0)).revision, index.revision);
    final changed = await AnnotationResolver(reader: FlowAnnotationEvidenceReader(reopened), codec: const JsonAnnotationAnchorProofCodec()).resolve(annotation);
    expect(changed.reason, AnnotationResolutionReason.changedSource);
  });

  test('converted artifact digest does not manufacture evidence when the old input exposes only a cache hint', () async {
    legacy.decorate = (delegate) => _FixedSearchSession(delegate, (_) {});
    final selected = await factory().open(publication);
    addTearDown(selected.close);
      expect(
        (selected as FlowCompatibilityReadingSession).compatibilityReason,
        isNull,
      );
    expect((selected as FlowAnnotationEvidenceReadingSession).annotationSourceIdentity, isNull);
  });

  for (final fixedInput in [true, false]) {
    test(
      'single chapter latest records keep fixed input boundary fixed=$fixedInput',
      () async {
        await source.writeAsBytes(
          _boundedChapterFixture(chapterCount: 1, charactersPerChapter: 40000),
        );
        final independent = await LocalFlowReadingSessionFactory().open(
          publication,
        );
        final chapter = await (independent as FlowSearchReadingSession)
            .loadSearchChapter(0);
        final index = FlowTextIndex(chapter);
        await independent.close();
        final reads = <int>[];
        legacy.decorate = (delegate) => fixedInput
            ? _FixedSearchSession(delegate, reads.add)
            : _OrderedSearchSession(delegate, reads.add);
        var recordLoads = 0;
        final readsAtRecordLoad = <int>[];
        for (final invalid in [false, true]) {
          final session = await factory(
            loadRecords: (_) async {
              // 最新记录仍在完整章节和锚点证明后加载，不能缓存上一轮记录。
              recordLoads++;
              readsAtRecordLoad.add(reads.length);
              return FlowReadingCompatibilityRecords(
                progress: ReadingProgress(
                  publicationId: publication.id,
                  locator: TextOffsetLocator(
                    chapterIndex: 0,
                    offset: 0,
                    textRange: invalid
                        ? TextRange(
                            chapterKey: index.chapterKey,
                            revision: 'changed',
                            start: 12,
                            end: 12,
                          )
                        : index.range(12, 12),
                  ),
                  updatedAt: DateTime.utc(2026, 11, 26),
                ),
              );
            },
          ).open(publication);
          try {
            expect(
              (session as FlowCompatibilityReadingSession).compatibilityReason,
              invalid ? FlowCompatibilityReason.unsupportedRecords : isNull,
            );
          } finally {
            await session.close();
          }
        }
        expect(recordLoads, 2);
        expect(readsAtRecordLoad, fixedInput ? [1, 2] : [1, 3]);
        expect(reads, List.filled(fixedInput ? 2 : 4, 0));
      },
    );
  }

  test(
    'multiple fixed chapters keep bounded proof and reread record chapter',
    () async {
      await source.writeAsBytes(_boundedChapterFixture());
      final independent = await LocalFlowReadingSessionFactory().open(
        publication,
      );
      final index = FlowTextIndex(
        await (independent as FlowSearchReadingSession).loadSearchChapter(0),
      );
      await independent.close();
      final reads = <int>[];
      legacy.decorate = (delegate) => _FixedSearchSession(delegate, reads.add);
      final session = await factory(
        loadRecords: (_) async {
          expect(reads, [0, 1, 2, 3, 4]);
          return FlowReadingCompatibilityRecords(
            progress: ReadingProgress(
              publicationId: publication.id,
              locator: TextOffsetLocator(
                chapterIndex: 0,
                offset: 0,
                textRange: index.range(0, 0),
              ),
              updatedAt: DateTime.utc(2026, 11, 26),
            ),
          );
        },
      ).open(publication);
      try {
        expect(
          (session as FlowCompatibilityReadingSession).compatibilityReason,
          isNull,
        );
        expect(reads, [0, 1, 2, 3, 4, 0]);
      } finally {
        await session.close();
      }
    },
  );

  for (final (longFirst, charactersPerChapter, firstBatch) in [
    (false, null, [0, 1, 2, 3]),
    (true, null, [0]),
    (false, 10000, [0, 1, 2]),
    (false, 8192, [0, 1, 2, 3]),
    (false, 8193, [0, 1, 2]),
  ]) {
    test(
      'preflight bounds in-flight chapters and holds records longFirst=$longFirst characters=$charactersPerChapter',
      () async {
        await source.writeAsBytes(
          _boundedChapterFixture(
            longFirst: longFirst,
            charactersPerChapter: charactersPerChapter,
          ),
        );
        late _GatedSearchSession gated;
        late _ObservedChapterReader reader;
        final prepared = Completer<void>();
        legacy.decorate = (session) {
          gated = _GatedSearchSession(session);
          prepared.complete();
          return gated;
        };
        final backend = _ChapterConverter((_) async {
          final artifact = await converter.convertChapters(publication);
          reader = _ObservedChapterReader(
            artifact.reader,
            (chapter) => chapter,
          );
          return FlowChapterConversionArtifact(
            key: artifact.key,
            result: artifact.result,
            reader: reader,
          );
        });
        var recordsRead = false;
        final opening = factory(
          conversion: backend,
          loadRecords: (_) async {
            recordsRead = true;
            return const FlowReadingCompatibilityRecords();
          },
        ).open(publication);
        try {
          await prepared.future;
          await gated.searchStarted.future;
          if (!longFirst) await gated.secondSearchStarted.future;
          expect(gated.requested, firstBatch);
          expect(reader.seen, firstBatch);
          expect(recordsRead, isFalse);
        } finally {
          if (!gated.release.isCompleted) gated.release.complete();
          await (await opening).close();
        }
        expect(gated.requested, [0, 1, 2, 3, 4]);
        expect(reader.seen, [0, 1, 2, 3, 4]);
        expect(recordsRead, isTrue);
        expect(gated.closed, isTrue);
        expect(gated.finishedWhenCloseCalled, gated.requested.toSet());
      },
    );
  }

  test('oversized single chapter defers target until legacy while anchors stay in flight', () async {
    await source.writeAsBytes(
      _boundedChapterFixture(chapterCount: 1, charactersPerChapter: 40000),
    );
    late _GatedSearchSession gated;
    late _ObservedChapterReader reader;
    final prepared = Completer<void>();
    final releaseAnchors = Completer<void>();
    final convertedLoaded = Completer<void>();
    legacy.decorate = (session) {
      gated = _GatedSearchSession(session, anchorRelease: releaseAnchors);
      prepared.complete();
      return gated;
    };
    final backend = _ChapterConverter((_) async {
      final artifact = await converter.convertChapters(publication);
      reader = _ObservedChapterReader(artifact.reader, (chapter) {
        if (!convertedLoaded.isCompleted) convertedLoaded.complete();
        return chapter;
      });
      return FlowChapterConversionArtifact(
        key: artifact.key,
        result: artifact.result,
        reader: reader,
      );
    });
    var recordsRead = false;
    final opening = factory(
      conversion: backend,
      loadRecords: (_) async {
        recordsRead = true;
        return const FlowReadingCompatibilityRecords();
      },
    ).open(publication);
    await prepared.future;
    await gated.searchStarted.future;
    try {
      expect(gated.anchorStarted.isCompleted, isTrue);
      expect(reader.seen, isEmpty);
      expect(recordsRead, isFalse);
      gated.release.complete();
      await convertedLoaded.future;
      expect(gated.finished, {0});
      expect(releaseAnchors.isCompleted, isFalse);
      expect(recordsRead, isFalse);
      releaseAnchors.complete();
      final session = await opening;
      expect(
        (session as FlowCompatibilityReadingSession).compatibilityReason,
        isNull,
      );
      expect(recordsRead, isTrue);
    } finally {
      if (!gated.release.isCompleted) gated.release.complete();
      if (!releaseAnchors.isCompleted) releaseAnchors.complete();
      await (await opening).close();
    }
    expect(reader.closed, isTrue);
    expect(gated.closed, isTrue);
  });

  for (final cancelWaitingRead in [false, true]) {
    test('oversized single chapter drains anchors without target after legacy abort cancel=$cancelWaitingRead', () async {
      await source.writeAsBytes(
        _boundedChapterFixture(chapterCount: 1, charactersPerChapter: 40000),
      );
      late _GatedSearchSession gated;
      late _ObservedChapterReader reader;
      final prepared = Completer<void>();
      final releaseAnchors = Completer<void>();
      legacy.decorate = (session) {
        gated = _GatedSearchSession(
          session,
          anchorRelease: releaseAnchors,
          searchFailure: cancelWaitingRead
              ? null
              : const FileSystemException('legacy unavailable'),
        );
        prepared.complete();
        return gated;
      };
      final backend = _ChapterConverter((_) async {
        final artifact = await converter.convertChapters(publication);
        reader = _ObservedChapterReader(artifact.reader, (chapter) => chapter);
        return FlowChapterConversionArtifact(
          key: artifact.key,
          result: artifact.result,
          reader: reader,
        );
      });
      var cancelled = false;
      var recordsRead = false;
      final opening = factory(
        conversion: backend,
        loadRecords: (_) async {
          recordsRead = true;
          return const FlowReadingCompatibilityRecords();
        },
      ).openCancellable(publication, isCancelled: () => cancelled);
      final rejected = cancelWaitingRead
          ? expectLater(opening, throwsA(isA<FlowConversionCancelled>()))
          : null;
      await prepared.future;
      await gated.searchStarted.future;
      try {
        expect(gated.anchorStarted.isCompleted, isTrue);
        expect(reader.seen, isEmpty);
        cancelled = cancelWaitingRead;
        gated.release.complete();
        await gated.firstSearchFinished.future;
        expect(reader.seen, isEmpty);
        expect(reader.closed, isFalse);
        expect(gated.closed, isFalse);
        expect(recordsRead, isFalse);
        releaseAnchors.complete();
        if (cancelWaitingRead) {
          await rejected;
        } else {
          final recovered = await opening;
          expect(
            (recovered as FlowCompatibilityReadingSession).compatibilityReason,
            FlowCompatibilityReason.changedDocument,
          );
          expect(reader.closed, isTrue);
          expect(gated.closed, isFalse);
          expect((await recovered.loadChapter(0)).text.length, 40000);
        }
      } finally {
        cancelled = cancelWaitingRead;
        if (!gated.release.isCompleted) gated.release.complete();
        if (!releaseAnchors.isCompleted) releaseAnchors.complete();
        if (cancelWaitingRead) {
          await rejected;
        } else {
          await (await opening).close();
        }
      }
      expect(reader.seen, isEmpty);
      expect(recordsRead, isFalse);
      expect(reader.closed, isTrue);
      expect(gated.closed, isTrue);
      expect(gated.finishedWhenCloseCalled, {0});
    });
  }

  test(
    'same-chapter preflight starts anchors while the legacy read is pending',
    () async {
      late _GatedSearchSession gated;
      final prepared = Completer<void>();
      legacy.decorate = (session) {
        gated = _GatedSearchSession(session);
        prepared.complete();
        return gated;
      };
      var recordsRead = false;
      final opening = factory(
        loadRecords: (_) async {
          recordsRead = true;
          return const FlowReadingCompatibilityRecords();
        },
      ).open(publication);
      // 装配发生在异步 open 中；等待外部读取边界，而非固定延时。
      await prepared.future;
      await gated.searchStarted.future;
      try {
        expect(gated.anchorStarted.isCompleted, isTrue);
        expect(recordsRead, isFalse);
      } finally {
        gated.release.complete();
        await (await opening).close();
      }
      expect(recordsRead, isTrue);
    },
  );

  for (final acceptCancellation in [false, true]) {
    test(
      'anchor I/O failure drains four reads and preserves recovery cancel=$acceptCancellation',
      () async {
        await source.writeAsBytes(_boundedChapterFixture());
        late _GatedSearchSession gated;
        final prepared = Completer<void>();
        legacy.decorate = (session) {
          gated = _GatedSearchSession(
            session,
            anchorFailure: const FileSystemException('anchor unavailable'),
          );
          prepared.complete();
          return gated;
        };
        var cancelled = false;
        var recordsRead = false;
        final opening = factory(
          loadRecords: (_) async {
            recordsRead = true;
            return const FlowReadingCompatibilityRecords();
          },
        ).openCancellable(publication, isCancelled: () => cancelled);
        final rejected = acceptCancellation
            ? expectLater(opening, throwsA(isA<FlowConversionCancelled>()))
            : null;
        await prepared.future;
        await gated.searchStarted.future;
        try {
          expect(gated.anchorStarted.isCompleted, isTrue);
          expect(gated.requested, [0, 1, 2, 3]);
          expect(recordsRead, isFalse);
        } finally {
          cancelled = acceptCancellation;
          gated.release.complete();
          if (acceptCancellation) {
            await rejected;
          } else {
            final recovered = await opening;
            expect(
              (recovered as FlowCompatibilityReadingSession)
                  .compatibilityReason,
              FlowCompatibilityReason.changedDocument,
            );
            expect(gated.closed, isFalse);
            expect(
              (await recovered.loadChapter(4)).text,
              contains('Chapter 4 text'),
            );
            await recovered.close();
          }
        }
        expect(recordsRead, isFalse);
        expect(gated.closed, isTrue);
        expect(gated.requested, [0, 1, 2, 3]);
        expect(gated.finishedWhenCloseCalled, {0, 1, 2, 3});
      },
    );
  }

  test('streamed proof checks the final chapter before records and releases a rejected reader', () async {
    late _ObservedChapterReader reader;
    final order = <String>[];
    legacy.decorate = (session) =>
        _OrderedSearchSession(session, (i) => order.add('old$i'));
    var recordsLoaded = false;
    final backend = _ChapterConverter((cancelled) async {
      final artifact = await converter.convertChapters(
        publication,
        isCancelled: cancelled,
      );
      reader = _ObservedChapterReader(artifact.reader, (chapter) {
        order.add('new${chapter.index}');
        return chapter.index == 1
            ? FlowChapter(
                index: 1,
                title: chapter.title,
                text: 'Late changed text',
                sourceKey: chapter.sourceKey,
                blocks: const [
                  FlowBlock.text([FlowInline(text: 'Late changed text')]),
                ],
              )
            : chapter;
      });
      return FlowChapterConversionArtifact(
        key: artifact.key,
        result: artifact.result,
        reader: reader,
      );
    });
    final selected = await factory(
      conversion: backend,
      loadRecords: (_) async {
        recordsLoaded = true;
        return const FlowReadingCompatibilityRecords();
      },
    ).open(publication);
    try {
      expect(
        (selected as FlowCompatibilityReadingSession).compatibilityReason,
        FlowCompatibilityReason.changedDocument,
      );
      expect(reader.seen, [0, 1]);
      // 请求按章节发起，但两章的磁盘读取允许以任意顺序完成。
      expect(order.take(2), ['old0', 'old1']);
      expect(order.skip(2), unorderedEquals(['new0', 'new1']));
      expect(reader.closed, isTrue);
      expect(recordsLoaded, isFalse);
      expect((await selected.loadChapter(0)).hasTransitionalHtml, isTrue);
    } finally {
      await selected.close();
    }
  });

  test('real chapter preflight validates both parts of one cross-chapter annotation', () async {
    final old = await legacy.open(publication);
    final first = await (old as FlowSearchReadingSession).loadSearchChapter(0);
    final second = await (old as FlowSearchReadingSession).loadSearchChapter(1);
    await old.close();
    final firstIndex = FlowTextIndex(first);
    final secondIndex = FlowTextIndex(second);
    final firstRange = firstIndex.range(firstIndex.end - 4, firstIndex.end);
    final secondRange = secondIndex.range(0, 6);
    final time = DateTime.utc(2026, 11, 25);
    ReadingAnnotation note({bool stale = false}) => ReadingAnnotation(
      id: 'one-cross-chapter-note',
      publicationId: publication.id,
      quote:
          '${firstIndex.textFor(firstRange)}\n${secondIndex.textFor(secondRange)}',
      note: 'One note',
      color: AnnotationColor.blue,
      createdAt: time,
      updatedAt: time,
      locator: TextMultiChapterLocator([
        TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          chapterId: first.sourceKey,
          textRange: firstRange,
        ),
        TextOffsetLocator(
          chapterIndex: 1,
          offset: 0,
          chapterId: second.sourceKey,
          textRange: stale
              ? TextRange(
                  chapterKey: secondRange.chapterKey,
                  revision: 'stale',
                  start: secondRange.start,
                  end: secondRange.end,
                )
              : secondRange,
        ),
      ]),
    );
    final original = note();
    records = FlowReadingCompatibilityRecords(annotations: [original]);
    final selected = await factory().open(publication);
    try {
      expect(
        (selected as FlowCompatibilityReadingSession).compatibilityReason,
        isNull,
      );
      final parts = (original.locator as TextMultiChapterLocator).ranges;
      for (final part in parts) {
        expect(
          FlowTextIndex(await selected.loadChapter(part.chapterIndex))
              .validate(part.textRange!),
          TextRangeStatus.resolved,
        );
      }
      expect(records.annotations.single, same(original));
    } finally {
      await selected.close();
    }
    final invalid = note(stale: true);
    records = FlowReadingCompatibilityRecords(annotations: [invalid]);
    final rejected = await factory().open(publication);
    try {
      expect(
        (rejected as FlowCompatibilityReadingSession).compatibilityReason,
        FlowCompatibilityReason.unsupportedRecords,
      );
      expect(records.annotations.single, same(invalid));
    } finally {
      await rejected.close();
    }
  });

  test('streamed record validation uses explicit identity on nonzero chapters and validates every group', () async {
    final old = await legacy.open(publication);
    final first = await (old as FlowSearchReadingSession).loadSearchChapter(0);
    final second = await (old as FlowSearchReadingSession).loadSearchChapter(1);
    await old.close();
    final secondIndex = FlowTextIndex(second);
    // 明确身份优先于陈旧数字索引，与既有完整迁移规则保持一致。
    final position = TextOffsetLocator(
      chapterIndex: 0,
      chapterId: second.sourceKey,
      offset: 0,
      textRange: secondIndex.range(0, 6),
    );
    final firstPosition = TextOffsetLocator(
      chapterIndex: 0,
      chapterId: first.sourceKey,
      offset: 0,
      textRange: FlowTextIndex(first).range(0, 5),
    );
    final time = DateTime.utc(2026, 11, 24);
    ReadingAnnotation annotation(String quote) => ReadingAnnotation(
      id: 'first-note',
      note: 'Kept',
      updatedAt: time,
      publicationId: publication.id,
      locator: firstPosition,
      quote: quote,
      color: AnnotationColor.green,
      createdAt: time,
    );
    records = FlowReadingCompatibilityRecords(
      progress: ReadingProgress(
        publicationId: publication.id,
        locator: position,
        updatedAt: time,
      ),
      bookmarks: [
        ReadingBookmark(
          id: 'second-bookmark',
          publicationId: publication.id,
          name: 'Second',
          locator: position,
          createdAt: time,
        ),
      ],
      annotations: [annotation('First')],
      speechLocators: [position],
    );
    final good = await factory().open(publication);
    try {
      expect(
        (good as FlowCompatibilityReadingSession).compatibilityReason,
        isNull,
      );
      expect(
        FlowTextIndex(await good.loadChapter(1)).validate(position.textRange!),
        TextRangeStatus.resolved,
      );
      expect(identical(records.progress!.locator, position), isTrue);
      expect((records.progress!.locator as TextOffsetLocator).chapterIndex, 0);
    } finally {
      await good.close();
    }
    for (final invalid in [
      FlowReadingCompatibilityRecords(
        progress: records.progress,
        annotations: [annotation('Wrong quote')],
      ),
      FlowReadingCompatibilityRecords(
        progress: records.progress,
        speechLocators: [
          TextOffsetLocator(
            chapterIndex: 1,
            chapterId: second.sourceKey,
            offset: 30,
          ),
        ],
      ),
    ]) {
      records = invalid;
      final rejected = await factory().open(publication);
      try {
        expect(
          (rejected as FlowCompatibilityReadingSession).compatibilityReason,
          FlowCompatibilityReason.unsupportedRecords,
        );
        expect(
          await FlowConversionCacheGuard(Directory('${directory.path}/cache'))
              .maintain(() async {}),
          isTrue,
        );
      } finally {
        await rejected.close();
      }
    }
  });

  test(
    'streamed media proof rejects a source edit after chapter preparation',
    () async {
      await source.writeAsBytes(mediaOverlayFixture());
      final backend = _ChapterConverter((cancelled) async {
        final artifact = await converter.convertChapters(
          publication,
          isCancelled: cancelled,
        );
        await source.writeAsBytes(epubConversionFixture());
        return artifact;
      });
      final rejected = await factory(conversion: backend).open(publication);
      try {
        expect(
          (rejected as FlowCompatibilityReadingSession).compatibilityReason,
          FlowCompatibilityReason.mediaOverlayMismatch,
        );
        expect(
          await FlowConversionCacheGuard(Directory('${directory.path}/cache'))
              .maintain(() async {}),
          isTrue,
        );
      } finally {
        await rejected.close();
      }
    },
  );

  test('formal chapter session holds its lease until close and cancellation after preflight releases it', () async {
    final session = await factory().open(publication);
    final root = Directory('${directory.path}/cache');
    final guard = FlowConversionCacheGuard(root);
    try {
      expect(
        session.document.chapters.every(
          (chapter) => chapter.blocks.isEmpty && chapter.text.isEmpty,
        ),
        isTrue,
      );
      expect(await guard.maintain(() async {}), isFalse);
      expect((await session.loadChapter(0)).blocks, isNotEmpty);
    } finally {
      await session.close();
    }
    expect(await guard.maintain(() async {}), isTrue);
    var cancelled = false;
    await expectLater(
      factory(
        loadRecords: (_) async {
          cancelled = true;
          return records;
        },
      ).openCancellable(publication, isCancelled: () => cancelled),
      throwsA(isA<FlowConversionCancelled>()),
    );
    expect(await guard.maintain(() async {}), isTrue);
    final fallback = await factory(
      loadRecords: (_) async =>
          throw const FileSystemException('records unavailable'),
    ).open(publication);
    try {
      expect(
        (fallback as FlowCompatibilityReadingSession).compatibilityReason,
        FlowCompatibilityReason.recordsUnavailable,
      );
      expect(await guard.maintain(() async {}), isTrue);
    } finally {
      await fallback.close();
    }
  });

  test('real ZIP switches to blocks, keeps records and source, then reopens from cache', () async {
    final initial = await legacy.open(publication);
    final chapter = await (initial as FlowSearchReadingSession)
        .loadSearchChapter(0);
    final index = FlowTextIndex(chapter);
    final position = TextOffsetLocator(
      chapterIndex: 0,
      chapterId: chapter.sourceKey,
      offset: 0,
      textRange: index.range(0, 5),
    );
    final now = DateTime.utc(2026, 11, 20);
    final progress = ReadingProgress(
      publicationId: 'book',
      locator: position,
      updatedAt: now,
    );
    final bookmark = ReadingBookmark(
      id: 'mark',
      publicationId: 'book',
      name: 'Saved',
      locator: position,
      createdAt: now,
    );
    final annotation = ReadingAnnotation(
      id: 'note',
      publicationId: 'book',
      locator: position,
      quote: index.textFor(position.textRange!)!,
      color: AnnotationColor.green,
      note: 'Keep this note',
      createdAt: now,
      updatedAt: now,
    );
    records = FlowReadingCompatibilityRecords(
      progress: progress,
      bookmarks: [bookmark],
      annotations: [annotation],
      speechLocators: [position],
    );
    await initial.close();
    final original = await source.readAsBytes();
    for (var open = 0; open < 2; open++) {
      final session = await factory().open(publication);
      expect(
        (session as FlowCompatibilityReadingSession).compatibilityReason,
        isNull,
      );
      final current = await session.loadChapter(0);
      expect(current.blocks, isNotEmpty);
      expect(current.transitionalHtml, isNull);
      expect(current.sourceKey, chapter.sourceKey);
      expect(
        FlowTextIndex(current).validate(position.textRange!),
        TextRangeStatus.resolved,
      );
      final target = await (session as FlowLinkReadingSession).loadLinkContent(
        const FlowLinkTarget(chapterIndex: 1, anchor: 'target'),
      );
      expect(target, isNotNull);
      expect(records.progress, same(progress));
      expect(records.bookmarks.single, same(bookmark));
      expect(records.annotations.single, same(annotation));
      expect(await source.readAsBytes(), original);
      await session.close();
      await session.close();
      expect(() => session.loadChapter(0), throwsStateError);
    }
  });

  test('obfuscated font reaches registration through real conversion and cold cache without changing old ranges', () async {
    final plain = Uint8List(1500)..setAll(0, containerFont());
    await source.writeAsBytes(obfuscatedFontFixture(font: plain));
    final original = await source.readAsBytes();
    final old = await legacy.open(publication);
    final before = FlowTextIndex(
      await (old as FlowSearchReadingSession).loadSearchChapter(0),
    );
    final range = before.range(0, 5);
    await old.close();
    records = FlowReadingCompatibilityRecords(
      progress: ReadingProgress(
        publicationId: publication.id,
        locator: TextOffsetLocator(
          chapterIndex: 0,
          chapterId: before.chapterKey,
          offset: 0,
          textRange: range,
        ),
        updatedAt: DateTime.utc(2026, 11, 21),
      ),
    );
    var registered = 0;
    for (var attempt = 0; attempt < 2; attempt++) {
      final service = attempt == 0
          ? converter
          : LocalEpubFlowConversion(
              LocalFlowConversionArtifacts(
                Directory('${directory.path}/cache'),
                write: (_, _) async =>
                    throw const FileSystemException('Cache hit must not write'),
              ),
            );
      final session = await factory(
        conversion: service,
        registerFont: (font) async {
          registered++;
          expect(font.faces.single, plain);
        },
      ).open(publication);
      expect(
        (session as FlowCompatibilityReadingSession).compatibilityReason,
        isNull,
      );
      await (session as FlowSearchReadingSession).loadSearchChapter(0);
      expect(registered, attempt);
      final chapter = await session.loadChapter(0);
      expect(chapter.embeddedFonts.single.faces.single, plain);
      expect(chapter.transitionalHtml, isNull);
      expect(FlowTextIndex(chapter).validate(range), TextRangeStatus.resolved);
      expect(registered, attempt + 1);
      expect(await source.readAsBytes(), original);
      await session.close();
    }
  });

  test(
    'conversion failure keeps legacy layout and succeeds on reopen',
    () async {
      final unavailable = _Converter(
        (_) async => throw const FileSystemException('cache full'),
      );
      final session = await factory(conversion: unavailable).open(publication);
      expect(
        (session as FlowCompatibilityReadingSession).compatibilityReason,
        FlowCompatibilityReason.conversionUnavailable,
      );
      expect((await session.loadChapter(0)).transitionalHtml, isNotNull);
      await session.close();
      final recovered = await factory().open(publication);
      addTearDown(recovered.close);
      expect(
        (recovered as FlowCompatibilityReadingSession).compatibilityReason,
        isNull,
      );
      expect((await recovered.loadChapter(0)).blocks, isNotEmpty);
    },
  );

  test('cleaned canonical text changes retain the old layout', () async {
    await source.writeAsBytes(epubConversionFixture());
    final session = await factory().open(publication);
    addTearDown(session.close);
    expect(
      (session as FlowCompatibilityReadingSession).compatibilityReason,
      FlowCompatibilityReason.changedDocument,
    );
    expect((await session.loadChapter(0)).transitionalHtml, isNotNull);
  });

  test(
    'unverified pixel progress and speech queues retain the old layout',
    () async {
      const unverified = TextOffsetLocator(chapterIndex: 0, offset: 40);
      for (final speech in [false, true]) {
        records = FlowReadingCompatibilityRecords(
          progress: speech
              ? null
              : ReadingProgress(
                  publicationId: 'book',
                  locator: unverified,
                  updatedAt: DateTime.utc(2026),
                ),
          speechLocators: speech ? [unverified] : [],
        );
        final session = await factory().open(publication);
        expect(
          (session as FlowCompatibilityReadingSession).compatibilityReason,
          FlowCompatibilityReason.unsupportedRecords,
        );
        expect((await session.loadChapter(0)).transitionalHtml, isNotNull);
        await session.close();
      }
    },
  );

  test('record read failure preserves legacy reading', () async {
    final session = await factory(
      loadRecords: (_) async =>
          throw const FileSystemException('records unavailable'),
    ).open(publication);
    addTearDown(session.close);
    expect(
      (session as FlowCompatibilityReadingSession).compatibilityReason,
      FlowCompatibilityReason.recordsUnavailable,
    );
    expect((await session.loadChapter(0)).transitionalHtml, isNotNull);
  });

  test(
    'changed anchors with identical canonical text refuse the switch',
    () async {
      final altered = _Converter((cancelled) async {
        final original = await converter.convert(
          publication,
          isCancelled: cancelled,
        );
        final book = original.book;
        return FlowConversionArtifact(
          key: original.key,
          book: ConvertedFlowBook(
            document: book.document,
            footnotes: book.footnotes,
            chapterKeyPrefixes: book.chapterKeyPrefixes,
            anchors: [
              {
                ...book.anchors.first,
                'unexpected': [0],
              },
              ...book.anchors.skip(1),
            ],
          ),
        );
      });
      final session = await factory(conversion: altered).open(publication);
      addTearDown(session.close);
      expect(
        (session as FlowCompatibilityReadingSession).compatibilityReason,
        FlowCompatibilityReason.changedAnchors,
      );
      expect((await session.loadChapter(0)).transitionalHtml, isNotNull);
    },
  );

  test('cancellation reaches conversion, closes legacy and does not return fallback', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    var cancelled = false;
    final delayed = _Converter((check) async {
      entered.complete();
      await release.future;
      expect(check!(), isTrue);
      throw const FlowConversionCancelled();
    });
    final opening = factory(conversion: delayed)
        .openCancellable(publication, isCancelled: () => cancelled);
    await entered.future;
    cancelled = true;
    release.complete();
    await expectLater(opening, throwsA(isA<FlowConversionCancelled>()));
    expect(() => legacy.opened.single.loadChapter(0), throwsStateError);
    final retry = await factory().open(publication);
    addTearDown(retry.close);
    expect(
      (retry as FlowCompatibilityReadingSession).compatibilityReason,
      isNull,
    );
  });

  test('media overlay retains its real worker and audio extraction after switching', () async {
    await source.writeAsBytes(mediaOverlayFixture());
    final session = await factory().open(publication);
    addTearDown(session.close);
    expect(
      (session as FlowCompatibilityReadingSession).compatibilityReason,
      isNull,
    );
    expect((await session.loadChapter(0)).blocks, isNotEmpty);
    final media = session as FlowMediaOverlayReadingSession;
    expect(media.hasMediaOverlay, isTrue);
    final plan = await media.loadMediaOverlay();
    expect(plan!.cues, hasLength(2));
    for (final cue in plan.cues) {
      final chapter = await session.loadChapter(cue.locator.chapterIndex);
      expect(
        FlowTextIndex(chapter).validate(cue.locator.textRange!),
        TextRangeStatus.resolved,
      );
    }
    final audio = await media.prepareOverlayAudio(
      plan.cues.first.audioResource,
      Directory('${directory.path}/audio').uri,
    );
    expect(
      await File.fromUri(audio).readAsBytes(),
      Uint8List.fromList([1, 2, 3, 4]),
    );
    expect(await media.isMediaOverlayCurrent(), isTrue);
    await session.close();
    expect(() => legacy.opened.single.loadChapter(0), throwsStateError);
  });

  test(
    'source changed after conversion does not switch packaged narration',
    () async {
      await source.writeAsBytes(mediaOverlayFixture());
      final session = await factory(
        loadRecords: (_) async {
          await source.writeAsBytes(mediaOverlayFixture(audio: [5, 6]));
          return const FlowReadingCompatibilityRecords();
        },
      ).open(publication);
      addTearDown(session.close);
      expect(
        (session as FlowCompatibilityReadingSession).compatibilityReason,
        FlowCompatibilityReason.mediaOverlayMismatch,
      );
      expect((await session.loadChapter(0)).transitionalHtml, isNotNull);
      final recovered = await factory().open(publication);
      addTearDown(recovered.close);
      expect(
        (recovered as FlowCompatibilityReadingSession).compatibilityReason,
        isNull,
      );
    },
  );

  test('non EPUB skips conversion and record reads', () async {
    await source.writeAsString('Plain text');
    final text = Publication(
      id: 'text',
      title: 'Text',
      source: publication.source,
      format: PublicationFormat.text,
      assets: publication.assets,
    );
    final session = await factory(
      conversion: _Converter((_) async => throw StateError('Must not convert')),
      loadRecords: (_) async => throw StateError('Must not read records'),
    ).open(text);
    expect(session, same(legacy.opened.single));
    expect((await session.loadChapter(0)).text, 'Plain text');
  });
}

class _ChapterConverter
    implements FlowPublicationConverter, FlowChapterPublicationConverter {
  _ChapterConverter(this.action);
  final Future<FlowChapterConversionArtifact> Function(bool Function()?) action;
  @override
  Future<FlowChapterConversionArtifact> convertChapters(
    Publication publication, {
    bool Function()? isCancelled,
    String? sourceDigestHint,
  }) => action(isCancelled);
  @override
  Future<FlowConversionArtifact> convert(
    Publication publication, {
    bool Function()? isCancelled,
  }) => throw UnimplementedError('Chapter interface required');
}

class _ObservedChapterReader implements FlowChapterReader {
  _ObservedChapterReader(this.delegate, this.transform);
  final FlowChapterReader delegate;
  final FlowChapter Function(FlowChapter) transform;
  final seen = <int>[];
  var closed = false;
  @override
  Future<FlowChapter> loadChapter(int index) async {
    seen.add(index);
    return transform(await delegate.loadChapter(index));
  }

  @override
  Future<void> close() {
    closed = true;
    return delegate.close();
  }
}

class _OrderedSearchSession
    implements
        FlowReadingSession,
        FlowSearchReadingSession,
        FlowAnchorReadingSession {
  _OrderedSearchSession(this.delegate, this.onSearch);
  final FlowReadingSession delegate;
  final void Function(int) onSearch;
  @override
  FlowDocument get document => delegate.document;
  @override
  Future<FlowChapter> loadChapter(int index) => delegate.loadChapter(index);
  @override
  Future<FlowChapter> loadSearchChapter(int index) {
    onSearch(index);
    return (delegate as FlowSearchReadingSession).loadSearchChapter(index);
  }

  @override
  Future<Map<String, int>> loadUniqueAnchors(int index) =>
      (delegate as FlowAnchorReadingSession).loadUniqueAnchors(index);
  @override
  Future<void> close() => delegate.close();
}

class _GatedSearchSession extends _OrderedSearchSession {
  _GatedSearchSession(FlowReadingSession delegate, {
    this.anchorFailure,
    this.searchFailure,
    this.anchorRelease,
  })
    : super(delegate, (_) {});
  final Object? anchorFailure;
  final Object? searchFailure;
  final Completer<void>? anchorRelease;
  final firstSearchFinished = Completer<void>();
  final searchStarted = Completer<void>();
  final secondSearchStarted = Completer<void>();
  final requested = <int>[];
  final anchorStarted = Completer<void>();
  final release = Completer<void>();
  bool closed = false;
  final finished = <int>{};
  Set<int>? finishedWhenCloseCalled;
  @override
  Future<FlowChapter> loadSearchChapter(int index) async {
    requested.add(index);
    if (index == 1 && !secondSearchStarted.isCompleted) {
      secondSearchStarted.complete();
    }
    if (index == 0) {
      if (!searchStarted.isCompleted) searchStarted.complete();
      await release.future;
    }
    try {
      if (index == 0 && searchFailure != null) throw searchFailure!;
      return await super.loadSearchChapter(index);
    } finally {
      finished.add(index);
      if (index == 0 && !firstSearchFinished.isCompleted) {
        firstSearchFinished.complete();
      }
    }
  }

  @override
  Future<Map<String, int>> loadUniqueAnchors(int index) async {
    if (index == 0) {
      if (!anchorStarted.isCompleted) anchorStarted.complete();
      final gate = anchorRelease;
      if (gate != null) await gate.future;
      if (anchorFailure != null) throw anchorFailure!;
    }
    return super.loadUniqueAnchors(index);
  }

  @override
  Future<void> close() {
    finishedWhenCloseCalled = Set.of(finished);
    closed = true;
    return super.close();
  }
}

// 只观察真实固定输入会话的读取边界，不替换正文与身份规则。
class _FixedSearchSession extends _OrderedSearchSession
    implements FlowSourceDigestReadingSession {
  _FixedSearchSession(super.delegate, super.onSearch);
  @override
  String get sourceDigest =>
      (delegate as FlowSourceDigestReadingSession).sourceDigest;
}
