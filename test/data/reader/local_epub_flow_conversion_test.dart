import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/converted_flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/reader/book_text_search.dart';
import 'package:fbooks/application/speech/speech_passage.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';

class _OnMissRepository
    implements FlowConversionArtifactRepository, FlowChapterArtifactRepository {
  _OnMissRepository(this.delegate, this.onMiss);
  final FlowConversionArtifactRepository delegate;
  final Future<void> Function() onMiss;
  var chapterPublications = 0;
  @override
  Future<FlowConversionArtifact?> load(FlowConversionKey key) async {
    final result = await delegate.load(key);
    if (result == null) await onMiss();
    return result;
  }

  @override
  Future<FlowChapterConversionArtifact?> openChapters(
    FlowConversionKey key,
  ) async {
    final result = await (delegate as FlowChapterArtifactRepository)
        .openChapters(key);
    if (result == null) await onMiss();
    return result;
  }

  @override
  Future<void> publishChapters(
    FlowConversionKey key, {
    required Future<FlowChapterConversionResult> Function(
      Future<void> Function(FlowChapter) writeChapter,
    )
    produce,
    Future<void> Function()? beforePublish,
    bool Function()? isCancelled,
  }) {
    chapterPublications++;
    return (delegate as FlowChapterArtifactRepository).publishChapters(
      key,
      produce: produce,
      beforePublish: beforePublish,
      isCancelled: isCancelled,
    );
  }

  @override
  Future<void> publish(
    FlowConversionArtifact artifact, {
    bool Function()? isCancelled,
  }) => delegate.publish(artifact, isCancelled: isCancelled);
}

void main() {
  late Directory directory;
  late File source;
  late Directory cache;
  Publication publication() => Publication(
    id: 'book',
    title: 'Original metadata',
    format: PublicationFormat.epub,
    source: const LibrarySource(
      id: 'local',
      name: 'Local',
      kind: LibrarySourceKind.local,
    ),
    assets: [
      PublicationAsset(
        id: 'asset',
        publicationId: 'book',
        kind: PublicationAssetKind.localFile,
        location: source.uri,
      ),
    ],
  );
  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'fbooks-conversion-service-',
    );
    addTearDown(() => directory.delete(recursive: true));
    source = File('${directory.path}/original.epub');
    cache = Directory('${directory.path}/cache');
    await source.writeAsBytes(epubConversionFixture());
  });

  test('共享 CSS 只标记带坐标文字的底图章，分窗缓存重开保留判断', () async {
    const head =
        '<head><link rel="stylesheet" href="../styles/main.css"/></head>';
    await source.writeAsBytes(
      epubConversionFixture(
        first:
            '$head<body>${'<p>${'正文' * 100}</p>' * 180}'
            '<div class="map"><span class="pin">港口</span></div></body>',
        extraFiles: const {
          'OPS/text/b.xhtml': '$head<body><div class="map">普通正文</div></body>',
          'OPS/styles/main.css':
              '.map{position:relative;background-image:url(../images/pixel.gif)}'
              '.pin{position:absolute;right:2em;top:20%}',
        },
      ),
    );
    final service = LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
    );
    final first = await service.convertChapters(publication());
    await first.reader.close();
    final session = ConvertedFlowReadingSession.chapters(
      await service.convertChapters(publication()),
      chapterKeys: ['epub:a#', 'epub:b#'],
    );
    addTearDown(session.close);
    expect(session.document.chapters.first.requiresSpatialLayout, isTrue);
    expect(
      (await session.loadWindow(0, 0)).content.requiresSpatialLayout,
      isTrue,
    );
    final chapter = await session.loadChapter(0);
    expect(chapter.requiresSpatialLayout, isTrue);
    expect(chapter.text, endsWith('港口'));
    final ordinary = await session.loadChapter(1);
    expect(ordinary.blocks.single.background, isNotNull);
    expect(ordinary.requiresSpatialLayout, isFalse);
  });

  test('长章末尾的段内图片在窗口重组、冷重开和来源键映射后仍可识别', () async {
    await source.writeAsBytes(
      epubConversionFixture(
        first:
            '<body>${'<p>${'段落' * 100}</p>' * 180}'
            '<p><a href="b.xhtml"><img src="../images/pixel.gif"/></a>行内文字</p></body>',
        extraFiles: const {
          'OPS/text/b.xhtml':
              '<body><figure><img src="../images/pixel.gif"/>'
              '<figcaption>图注</figcaption></figure><p>独立段落</p></body>',
        },
      ),
    );
    final service = LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
    );
    final first = await service.convertChapters(publication());
    await first.reader.close();
    final reopened = await service.convertChapters(publication());
    final session = ConvertedFlowReadingSession.chapters(
      reopened,
      chapterKeys: ['epub:a#', 'epub:b#'],
    );
    addTearDown(session.close);
    expect(session.chapterWindows(0)!.ends.length, greaterThan(1));
    expect((await session.loadWindow(0, 0)).content.hasMixedImages, isTrue);
    final chapter = await session.loadChapter(0);
    expect(chapter.hasMixedImages, isTrue);
    final paragraph = chapter.blocks.last;
    expect(paragraph.text, '行内文字');
    final image = paragraph.inlines.first;
    expect(image.imageBytes, isNotEmpty);
    expect(image.linkTarget?.chapterIndex, 1);
    expect(image.imageLayout, isNotNull);
    expect((await session.loadChapter(1)).hasMixedImages, isFalse);
  });

  test('file-backed worker publishes million-character paragraph windows and preserves legacy chapter keys', () async {
    final text = '中文 ordinary paragraph ' * 50;
    await source.writeAsBytes(
      epubConversionFixture(
        first:
            '<html><body><h1 id="first">Heading</h1>${List.generate(1200, (i) => '<p>$i $text</p>').join()}</body></html>',
      ),
    );
    final service = LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
    );
    final artifact = await service.convertChapters(publication());
    final reader = artifact.reader as FlowChapterWindowReader;
    final windows = reader.chapterWindows(0)!;
    expect(windows.characterCount, greaterThan(1000000));
    final whole = await artifact.reader.loadChapter(0);
    final full = FlowTextIndex(whole);
    expect(windows.revision, full.revision);
    final session = ConvertedFlowReadingSession.chapters(
      artifact,
      chapterKeys: ['legacy:a', 'legacy:b'],
    );
    final renamed = session.chapterWindows(0)!;
    expect(renamed.chapterKey, 'legacy:a');
    final middle = await session.loadWindow(0, renamed.ends.length ~/ 2);
    expect(middle.content.sourceKey, 'legacy:a');
    expect(middle.content.text.length, lessThan(40000));
    expect(FlowTextIndex(await session.loadChapter(0)).revision, full.revision);
    final loaded = await session.loadChapter(0);
    final renamedFull = FlowTextIndex(loaded);
    final boundary = renamed.ends[1];
    final sourceOffset = FlowTextIndex.paragraphOffset(loaded.text, boundary);
    final query = loaded.text.substring(sourceOffset - 12, sourceOffset + 12);
    final updates = await const BookTextSearch()
        .search(FlowBookSearchSource(session), query, BookSearchRequest())
        .toList();
    final hits = [for (final update in updates) ...update.hits];
    expect(
      hits.any((hit) {
        final range = (hit.locator as TextOffsetLocator).textRange!;
        return range.start < boundary &&
            range.end > boundary &&
            renamedFull.validate(range) == TextRangeStatus.resolved;
      }),
      isTrue,
    );
    final passages = speechPassages(loaded);
    expect(passages.any((p) => p.locator.textRange!.end == boundary), isTrue);
    expect(passages.any((p) => p.locator.textRange!.start == boundary), isTrue);
    expect(
      passages.every(
        (p) =>
            renamedFull.validate(p.locator.textRange!) ==
            TextRangeStatus.resolved,
      ),
      isTrue,
    );
    expect(
      passages.map((p) => FlowTextIndex.normalize(p.text)).join(),
      renamedFull.text,
    );
    await session.close();
    final reopen = await service.convertChapters(publication());
    expect(
      (reopen.reader as FlowChapterWindowReader).chapterWindows(0)!.ends,
      windows.ends,
    );
    await reopen.reader.close();
  });

  test('snapshot digest hint reuses cache but never accepts a changed original or mismatched input', () async {
    final original = await source.readAsBytes();
    final digest = sha256.convert(original).toString();
    final service = LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
    );
    final first = await service.convertChapters(
      publication(),
      sourceDigestHint: digest,
    );
    await first.reader.close();
    final readOnly = LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(
        cache,
        write: (_, _) async => throw StateError('Cache hit must not write'),
      ),
    );
    final reused = await readOnly.convertChapters(
      publication(),
      sourceDigestHint: digest,
    );
    expect(
      LocalFlowConversionArtifacts.directoryNameForKey(reused.key),
      LocalFlowConversionArtifacts.directoryNameForKey(first.key),
    );
    await reused.reader.close();
    await source.writeAsBytes(
      epubConversionFixture(first: '<html><body>Changed</body></html>'),
    );
    // 即使旧摘要能命中完整缓存，最终原件复核仍须拒绝并释放reader。
    await expectLater(
      readOnly.convertChapters(publication(), sourceDigestHint: digest),
      throwsFormatException,
    );
    final uncached = LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(Directory('${directory.path}/other-cache')),
    );
    await expectLater(
      uncached.convertChapters(publication(), sourceDigestHint: digest),
      throwsFormatException,
    );
    await expectLater(
      service.convertChapters(publication(), sourceDigestHint: '../invalid'),
      throwsFormatException,
    );
    await source.writeAsBytes(original);
    final recovered = await service.convertChapters(
      publication(),
      sourceDigestHint: digest,
    );
    expect(
      LocalFlowConversionArtifacts.directoryNameForKey(recovered.key),
      LocalFlowConversionArtifacts.directoryNameForKey(first.key),
    );
    await recovered.reader.close();
  });

  test('chapter conversion publishes a lightweight snapshot and reuses it without writes', () async {
    final original = await source.readAsBytes();
    final inputs = Directory('${directory.path}/inputs');
    final first = await LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
      sourceSnapshots: EpubSourceSnapshots(inputs),
    ).convertChapters(publication());
    expect(
      await inputs.list().where((entry) => entry is Directory).toList(),
      isEmpty,
    );
    try {
      expect(
        first.result.index.document.chapters.every(
          (chapter) => chapter.text.isEmpty && chapter.blocks.isEmpty,
        ),
        isTrue,
      );
      expect(
        first.key.converterVersion,
        LocalEpubFlowConversion.chapterConverterVersion,
      );
      final next = await LocalEpubFlowConversion(
        LocalFlowConversionArtifacts(
          cache,
          write: (_, _) async =>
              throw const FileSystemException('writes disabled'),
        ),
        // 原件路径是文件，作为快照目录必然无效；缓存命中不应接触它。
        sourceSnapshots: EpubSourceSnapshots(Directory(source.path)),
      ).convertChapters(publication());
      try {
        expect(
          (await next.reader.loadChapter(0)).text,
          (await first.reader.loadChapter(0)).text,
        );
      } finally {
        await next.reader.close();
      }
      expect(await source.readAsBytes(), original);
    } finally {
      await first.reader.close();
    }
  });

  test('source mutation before chapter head publication is rejected and preserves the source', () async {
    final changed = epubConversionFixture(first: '<p>Changed source</p>');
    var injected = false;
    final repository = LocalFlowConversionArtifacts(
      cache,
      write: (file, bytes) async {
        await file.writeAsBytes(bytes, flush: true);
        if (file.path.endsWith('/index.json')) {
          await source.writeAsBytes(changed, flush: true);
          injected = true;
        }
      },
    );
    await expectLater(
      LocalEpubFlowConversion(repository).convertChapters(publication()),
      throwsFormatException,
    );
    expect(injected, isTrue);
    expect(await source.readAsBytes(), changed);
    expect(
      await cache
          .list(recursive: true)
          .where((file) => file.path.endsWith('/head'))
          .length,
      0,
    );
    final retried = await LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
    ).convertChapters(publication());
    try {
      expect((await retried.reader.loadChapter(0)).text, 'Changed source');
    } finally {
      await retried.reader.close();
    }
  });

  test('changed source after chapter lookup is rejected before staging or worker launch', () async {
    final changed = epubConversionFixture(
      first: '<p>New content after lookup</p>',
    );
    final realRepository = LocalFlowConversionArtifacts(cache);
    final repository = _OnMissRepository(realRepository, () async {
      await source.writeAsBytes(changed, flush: true);
    });
    await expectLater(
      LocalEpubFlowConversion(repository).convertChapters(publication()),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'reason',
          'EPUB source changed during conversion',
        ),
      ),
    );
    expect(repository.chapterPublications, 0);
    expect(await source.readAsBytes(), changed);
    expect(await cache.exists(), isFalse);
    final next = await LocalEpubFlowConversion(realRepository)
        .convertChapters(publication());
    try {
      expect(
        (await next.reader.loadChapter(0)).text,
        'New content after lookup',
      );
    } finally {
      await next.reader.close();
    }
  });

  test('cancellation after chapter lookup rejects the cold snapshot before staging', () async {
    var cancelled = false;
    final original = await source.readAsBytes();
    final realRepository = LocalFlowConversionArtifacts(cache);
    final repository = _OnMissRepository(realRepository, () async {
      cancelled = true;
    });
    await expectLater(
      LocalEpubFlowConversion(repository)
          .convertChapters(publication(), isCancelled: () => cancelled),
      throwsA(isA<FlowConversionCancelled>()),
    );
    expect(repository.chapterPublications, 0);
    expect(await source.readAsBytes(), original);
    expect(await cache.exists(), isFalse);
    final next = await LocalEpubFlowConversion(realRepository)
        .convertChapters(publication());
    await next.reader.close();
  });

  test('chapter worker cancellation aborts partial output and a later retry succeeds', () async {
    var cancelled = false;
    final inputs = Directory('${directory.path}/inputs');
    final repository = LocalFlowConversionArtifacts(
      cache,
      write: (file, bytes) async {
        await file.writeAsBytes(bytes, flush: true);
        if (file.path.endsWith('/0.json')) {
          expect(
            await inputs
                .list()
                .where(
                  (entry) =>
                      entry is Directory && entry.path.contains('/.input-'),
                )
                .length,
            1,
          );
          cancelled = true;
        }
      },
    );
    await expectLater(
      LocalEpubFlowConversion(
        repository,
        sourceSnapshots: EpubSourceSnapshots(inputs),
      ).convertChapters(publication(), isCancelled: () => cancelled),
      throwsA(isA<FlowConversionCancelled>()),
    );
    expect(
      await cache
          .list(recursive: true)
          .where((file) => file.path.endsWith('/head'))
          .length,
      0,
    );
    expect(
      await cache
          .list(recursive: true)
          .where((file) => file.path.contains('/.stage-'))
          .length,
      0,
    );
    expect(
      await inputs.list().where((entry) => entry is Directory).toList(),
      isEmpty,
    );
    final retried = await LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
    ).convertChapters(publication());
    try {
      expect((await retried.reader.loadChapter(0)).blocks, isNotEmpty);
    } finally {
      await retried.reader.close();
    }
  });

  test('failed chapter write drains the lookahead worker before removing its input', () async {
    final inputs = Directory('${directory.path}/inputs');
    final entered = Completer<void>();
    final release = Completer<void>();
    final original = await source.readAsBytes();
    final repository = LocalFlowConversionArtifacts(
      cache,
      write: (file, bytes) async {
        if (file.path.endsWith('/0.json')) {
          entered.complete();
          await release.future;
          throw const FileSystemException('Injected chapter write failure');
        }
        await file.writeAsBytes(bytes, flush: true);
      },
    );
    final failed = expectLater(
      LocalEpubFlowConversion(
        repository,
        sourceSnapshots: EpubSourceSnapshots(inputs),
      ).convertChapters(publication()),
      throwsA(isA<FileSystemException>()),
    );
    try {
      await entered.future;
      expect(
        await inputs
            .list()
            .where(
              (entry) => entry is Directory && entry.path.contains('/.input-'),
            )
            .length,
        1,
      );
    } finally {
      release.complete();
      await failed;
    }
    expect(await source.readAsBytes(), original);
    expect(await inputs.list().where((entry) => entry is Directory).length, 0);
    expect(
      await cache
          .list(recursive: true)
          .any(
            (entry) =>
                entry.path.endsWith('/head') || entry.path.contains('/.stage-'),
          ),
      isFalse,
    );
    final retried = await LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
    ).convertChapters(publication());
    try {
      expect((await retried.reader.loadChapter(0)).blocks, isNotEmpty);
    } finally {
      await retried.reader.close();
    }
  });

  test('real isolate conversion persists separately and a new service reuses the exact cache key', () async {
    final original = await source.readAsBytes();
    final artifact = await LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
    ).convert(publication());
    expect(await source.readAsBytes(), original);
    expect(publication().title, 'Original metadata');
    expect(publication().assets.single.location, source.uri);
    final reader = ConvertedFlowReadingSession(artifact.book);
    expect((await reader.loadChapter(0)).text, contains('First 中文 bold'));
    final cached = await LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(
        cache,
        write: (_, _) async =>
            throw const FileSystemException('writes unavailable'),
      ),
      sourceSnapshots: EpubSourceSnapshots(Directory(source.path)),
    ).convert(publication());
    expect(cached.key.sourceDigest, artifact.key.sourceDigest);
    expect(
      cached.book.document.chapters.first.text,
      artifact.book.document.chapters.first.text,
    );
    await source.delete();
    expect((await reader.loadChapter(0)).text, contains('First 中文 bold'));
    await expectLater(
      LocalEpubFlowConversion(LocalFlowConversionArtifacts(cache))
          .convert(publication()),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('failed input keeps original bytes and retry can publish a corrected source', () async {
    await source.writeAsString('broken epub');
    final service = LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
    );
    await expectLater(
      service.convert(publication()),
      throwsA(isA<Exception>()),
    );
    expect(await source.readAsString(), 'broken epub');
    expect(await cache.exists(), isFalse);
    await source.writeAsBytes(epubConversionFixture());
    expect(
      (await service.convert(publication())).book.document.chapters.length,
      2,
    );
  });

  test(
    'cancelling on a cache miss prevents publish and permits a clean retry',
    () async {
      var cancelled = false;
      final repository = LocalFlowConversionArtifacts(cache);
      final service = LocalEpubFlowConversion(
        _OnMissRepository(repository, () async {
          Timer.run(() => cancelled = true);
        }),
      );
      final original = await source.readAsBytes();
      await expectLater(
        service.convert(publication(), isCancelled: () => cancelled),
        throwsA(isA<FlowConversionCancelled>()),
      );
      expect(await cache.exists(), isFalse);
      expect(await source.readAsBytes(), original);
      expect(
        (await LocalEpubFlowConversion(repository).convert(publication()))
            .book
            .document
            .chapters
            .length,
        2,
      );
    },
  );

  test('a source edit during conversion is preserved and cannot publish stale derived content', () async {
    final changed = epubConversionFixture(
      first: '<body><p>Edited source</p></body>',
    );
    final service = LocalEpubFlowConversion(
      _OnMissRepository(LocalFlowConversionArtifacts(cache), () async {
        await source.writeAsBytes(changed);
      }),
    );
    await expectLater(service.convert(publication()), throwsFormatException);
    expect(await source.readAsBytes(), changed);
    expect(await cache.exists(), isFalse);
    final recovered = await LocalEpubFlowConversion(
      LocalFlowConversionArtifacts(cache),
    ).convert(publication());
    expect(recovered.book.document.chapters.first.text, 'Edited source');
  });
}
