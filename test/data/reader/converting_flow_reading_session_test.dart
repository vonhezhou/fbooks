import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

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
      expect(order, ['old0', 'new0', 'old1', 'new1']);
      expect(reader.closed, isTrue);
      expect(recordsLoaded, isFalse);
      expect((await selected.loadChapter(0)).hasTransitionalHtml, isTrue);
    } finally {
      await selected.close();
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
