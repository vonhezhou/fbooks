import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';

import '../support/converted_flow_fixture.dart';

import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/epub_conversion_fixture.dart';
import '../support/epub_nav_properties_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('EPUB 阅读会话重试', () {
    late File source;
    late ProviderContainer container;
    final provider = flowReadingSessionProvider('book');

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final directory = await Directory.systemTemp.createTemp('fbooks-nav-');
      source = File('${directory.path}/book.epub');
      final database = LocalDatabase.forTesting(NativeDatabase.memory());
      container = ProviderContainer(
        overrides: [
          localDatabaseProvider.overrideWithValue(database),
          flowConversionDirectoryProvider.overrideWith(
            (ref) async => Directory('${directory.path}/cache'),
          ),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await database.close();
        await directory.delete(recursive: true);
      });
      await container
          .read(publicationRepositoryProvider)
          .save(_epubPublication(source));
    });

    Future<AsyncValue<FlowReadingSession>> firstResult() {
      final first = Completer<AsyncValue<FlowReadingSession>>();
      container.listen(provider, (_, state) {
        if (!first.isCompleted && (state.hasError || state.hasValue)) {
          first.complete(state);
        }
      });
      return first.future;
    }

    Future<void> expectRecovered() async {
      final session = await container.read(provider.future);
      // Provider 销毁时异步释放租约，先等会话关闭再清理临时目录。
      addTearDown(session.close);
      expect((await session.loadChapter(0)).text, contains('Before'));
    }

    test('缺少目录仍可打开正文并按 spine 切章', () async {
      await source.writeAsBytes(epubNavPropertiesFixture(properties: 'scripted'));
      final first = await firstResult();
      final session = first.requireValue;
      addTearDown(session.close);
      expect(session.document.tableOfContents.map((e) => e.chapterIndex), [0, 1]);
      expect((await session.loadChapter(1)).text, contains('Second target'));
    });

    test('缺少目录且无可读 spine 时立即报错，修复原件后可重新打开', () async {
      await source.writeAsBytes(
        epubNavPropertiesFixture(
          properties: 'scripted',
          base: epubConversionFixture(spine: '<itemref idref="missing"/>'),
        ),
      );
      final failure = await firstResult();
      expect(failure.error, isA<FormatException>());
      expect(failure.retrying, isFalse);

      await source.writeAsBytes(epubNavPropertiesFixture());
      container.invalidate(provider);
      await expectRecovered();
    });

    test('本地文件暂时不可用时仍自动重试并恢复阅读', () async {
      final failure = await firstResult();
      expect(failure.error, isA<FileSystemException>());
      expect(failure.retrying, isTrue);

      await source.writeAsBytes(epubNavPropertiesFixture());
      await expectRecovered();
    });
  });

  test('lazy artifact Provider reclaims crashed leases and preserves fresh cache and library metadata', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-cache-provider-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final artifact = await convertedFlowFixture();
    final store = LocalFlowConversionArtifacts(directory);
    await store.publish(artifact);
    final abandoned = await Directory('${directory.path}/.lease-Abc123')
        .create();
    final database = LocalDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        localDatabaseProvider.overrideWithValue(database),
        flowConversionDirectoryProvider.overrideWith((ref) async => directory),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await database.close();
    });
    final publication = Publication(
      id: 'book',
      title: 'Keep metadata',
      format: PublicationFormat.epub,
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
    );
    await container.read(publicationRepositoryProvider).save(publication);
    final repository = await container.read(
      flowConversionArtifactsProvider.future,
    );
    expect(await abandoned.exists(), isFalse);
    expect(await repository.load(artifact.key), isNotNull);
    expect(
      (await container.read(publicationRepositoryProvider).listPublications())
          .single
          .title,
      'Keep metadata',
    );
  });

  test('formal Provider path preserves SQLite records and speech identity across reopen', () async {
    SharedPreferences.setMockInitialValues({});
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-flow-wiring-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final source = File('${directory.path}/book.epub');
    await source.writeAsBytes(
      epubConversionFixture(
        first: '<html><body><p id="first">First 中文 bold</p></body></html>',
      ),
    );
    final publication = _epubPublication(source);
    final databasePath = '${directory.path}/library.sqlite';
    final legacy = await LocalFlowReadingSessionFactory().open(publication);
    final chapter = await (legacy as FlowSearchReadingSession)
        .loadSearchChapter(0);
    await legacy.close();
    final index = FlowTextIndex(chapter);
    final locator = TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
      chapterId: chapter.sourceKey,
      textRange: index.range(0, 5),
    );
    final now = DateTime.utc(2026, 11, 20);

    Future<List<List<Map<String, Object?>>>> records(
      LocalDatabase db,
    ) async => [
      for (final table in [
        'stored_publications',
        'stored_publication_assets',
        'stored_reading_progresses',
        'stored_reading_bookmarks',
        'stored_reading_annotations',
      ])
        [
          for (final row in await db.customSelect('SELECT * FROM $table').get())
            row.data,
        ],
    ];

    List<List<Map<String, Object?>>>? expected;
    for (var attempt = 0; attempt < 2; attempt++) {
      final database = LocalDatabase.forTesting(
        NativeDatabase(File(databasePath)),
      );
      final container = ProviderContainer(
        overrides: [
          localDatabaseProvider.overrideWithValue(database),
          flowConversionArtifactsProvider.overrideWith(
            (ref) async => LocalFlowConversionArtifacts(
              Directory('${directory.path}/cache'),
            ),
          ),
        ],
      );
      try {
        if (attempt == 0) {
          await container.read(publicationRepositoryProvider).save(publication);
          await container
              .read(readingProgressRepositoryProvider)
              .save(
                ReadingProgress(
                  publicationId: 'book',
                  locator: locator,
                  updatedAt: now,
                ),
              );
          await container
              .read(readingBookmarkRepositoryProvider)
              .add(
                ReadingBookmark(
                  id: 'mark',
                  publicationId: 'book',
                  name: 'Bookmark',
                  locator: locator,
                  createdAt: now,
                ),
              );
          await container
              .read(readingAnnotationRepositoryProvider)
              .save(
                ReadingAnnotation(
                  id: 'annotation',
                  publicationId: 'book',
                  locator: locator,
                  quote: index.textFor(locator.textRange!)!,
                  note: 'Saved note',
                  color: AnnotationColor.pink,
                  createdAt: now,
                  updatedAt: now,
                ),
              );
          await container
              .read(speechPlaybackRepositoryProvider)
              .save(
                SpeechCheckpoint(
                  queue: [
                    SpeechQueueItem(
                      publicationId: 'book',
                      title: publication.title,
                      locator: locator,
                    ),
                  ],
                ),
              );
          expected = await records(database);
        }
        final provider = flowReadingSessionProvider('book');
        final subscription = container.listen(provider, (_, _) {});
        final session = await container.read(provider.future);
        expect(
          (session as FlowCompatibilityReadingSession).compatibilityReason,
          isNull,
        );
        final current = await session.loadChapter(0);
        expect(current.blocks, isNotEmpty);
        expect(current.transitionalHtml, isNull);
        expect(
          FlowTextIndex(current).validate(locator.textRange!),
          TextRangeStatus.resolved,
        );
        expect(await records(database), expected);
        final queue = await container
            .read(speechPlaybackRepositoryProvider)
            .load();
        expect(
          queue.queue.single.locator.textRange!.chapterKey,
          chapter.sourceKey,
        );
        expect(
          queue.queue.single.locator.textRange!.revision,
          locator.textRange!.revision,
        );
        await session.close();
        subscription.close();
      } finally {
        container.dispose();
        await database.close();
      }
    }
  });
}

Publication _epubPublication(File source) => Publication(
  id: 'book',
  title: 'Saved metadata',
  format: PublicationFormat.epub,
  source: const LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Local',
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
