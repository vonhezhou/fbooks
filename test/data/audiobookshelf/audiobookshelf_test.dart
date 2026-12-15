import 'package:fbooks/application/audiobookshelf/audiobookshelf_sessions.dart';
import 'package:fbooks/data/audiobookshelf/shared_preferences_listening_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_ebook.dart';
import 'package:fbooks/application/remote_files/remote_file_importer.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/data/import/file_shared_publication_identity.dart';
import 'package:fbooks/data/kavita/kavita_original_files.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';
import 'package:fbooks/application/library/publication_import_coordinator.dart';
import 'package:fbooks/data/preferences/shared_preferences_comic_archive_file_name_encoding_repository.dart';

import '../../support/epub_conversion_fixture.dart';

import 'package:fbooks/application/audiobookshelf/audiobookshelf_progress_sync.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/data/audio/embedded_audio_metadata_reader.dart';

import '../../support/audio_metadata_fixture.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_source_manager.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/audiobookshelf/http_audiobookshelf_client.dart';
import 'package:fbooks/data/audiobookshelf/local_audiobookshelf_importer.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../support/audiobookshelf_test_server.dart';
import '../../support/mansou_fakes.dart';

class _Files implements ManagedAssetStore {
  _Files(this.directory);
  final Directory directory;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final file = File('${directory.path}/$assetId.${fileName.split('.').last}');
    final sink = file.openWrite();
    try {
      await for (final chunk in bytes) {
        sink.add(chunk);
      }
      await sink.close();
      return file.uri;
    } catch (_) {
      await sink.close();
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  @override
  Future<void> delete(Uri location) => File.fromUri(location).delete();
}

class _Inspector implements AudioFileInspector {
  @override
  Future<bool> supportsSeeking(Uri file) async => true;

  @override
  Future<Duration> inspect(Uri file) async => const Duration(seconds: 60);
  @override
  Future<String> revision(Uri file) async =>
      (await sha256.bind(File.fromUri(file).openRead()).first).toString();
}

void main() {
  late AudiobookshelfTestServer server;
  late http.Client transport;
  late HttpAudiobookshelfClient client;
  late LocalDatabase database;
  late DriftPublicationRepository books;
  late DriftAudioTrackRepository tracks;
  late LocalAudiobookshelfImporter importer;
  late Directory directory;
  late LibrarySource source;
  late CatalogBook book;
  late MemoryMansouTokens tokens;
  setUp(() async {
    server = AudiobookshelfTestServer();
    await server.start();
    transport = http.Client();
    tokens = MemoryMansouTokens();
    source = LibrarySource(
      id: 'abs',
      kind: LibrarySourceKind.audiobookshelf,
      name: 'ABS',
      endpoint: server.endpoint,
    );
    await tokens.save(source.id, 'test-token');
    client = HttpAudiobookshelfClient(transport, tokens);
    database = LocalDatabase.forTesting(NativeDatabase.memory());
    books = DriftPublicationRepository(database);
    tracks = DriftAudioTrackRepository(database);
    directory = await Directory.systemTemp.createTemp('fbooks-abs-test-');
    importer = LocalAudiobookshelfImporter(
      client: client,
      database: database,
      publications: books,
      tracks: tracks,
      assets: _Files(directory),
      inspector: _Inspector(),
    );
    book = CatalogBook(
      source: source,
      key: 'item-1',
      sourceKey: 'library-1',
      title: 'Local audiobook',
      format: PublicationFormat.audio,
    );
  });
  tearDown(() async {
    transport.close();
    await server.close();
    await database.close();
    await directory.delete(recursive: true);
  });

  group('companion ebook', () {
    late Publication audio;
    late AudiobookshelfEbooks ebooks;
    late MansouImportCancellation token;
    Future<Publication> get() =>
        ebooks.acquire(audio, token, progress: (_, _) {}, committing: () {});
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      token = MansouImportCancellation();
      audio = await importer.acquire(book, token);
      server.ebook = epubConversionFixture();
      const identity = FileSharedPublicationIdentity();
      final store = _Files(directory);
      ebooks = AudiobookshelfEbooks(
        ManagedFileImport(
          validate: validateDownloadedOriginal,
          books: books,
          importer: LocalPublicationImporter(books, store),
          repairer: LocalPublicationRepairer(
            books,
            store,
            sharedIdentity: identity,
            comicArchiveFileNameEncodingRepository:
                SharedPreferencesComicArchiveFileNameEncodingRepository(),
          ),
          identity: identity,
          coordinator: PublicationImportCoordinator(),
          freeBytes: (_) async => null,
        ),
        client,
      );
    });
    test('identical bytes reuse one ebook with both source links', () async {
      final first = await get();
      final old = audio;
      final other = LibrarySource(
        id: 'second',
        name: 'Second',
        kind: source.kind,
        endpoint: source.endpoint,
      );
      await tokens.save(other.id, 'test-token');
      audio = await importer.acquire(
        CatalogBook(
          source: other,
          key: book.key,
          sourceKey: book.sourceKey,
          title: book.title,
          format: book.format,
        ),
        token,
      );
      final second = await get();
      expect(second.id, first.id);
      expect(
        ebookLinks(second),
        unorderedEquals([ebookOrigin(old), ebookOrigin(audio)]),
      );
      expect(
        second.assets.where((a) => a.kind == PublicationAssetKind.managedFile),
        hasLength(1),
      );
      await books.delete(old.id);
      expect((await get()).id, first.id);
    });
    test('pairs separate publications, reopens offline and repairs only identical content', () async {
      final track = (await tracks.list(audio.id)).last;
      await tracks.saveProgress(
        track.id,
        revision: track.revision,
        position: const Duration(seconds: 8),
        duration: track.duration,
        rate: 1,
      );
      final paired = await get();
      expect(paired.id, isNot(audio.id));
      expect(paired.format, PublicationFormat.epub);
      expect(ebookLinks(paired), contains(ebookOrigin(audio)));
      server.requests.clear();
      expect((await get()).id, paired.id);
      expect(server.requests, isEmpty);
      final file = File.fromUri(
        paired.assets
            .firstWhere((a) => a.kind == PublicationAssetKind.managedFile)
            .location,
      );
      await file.delete();
      final original = server.ebook;
      server.ebook = epubConversionFixture(extraName: 'new.txt');
      await expectLater(get(), throwsA(RemoteFileFailure.changed));
      server.ebook = original;
      expect((await get()).id, paired.id);
      expect(
        (await tracks.list(audio.id)).last.position,
        const Duration(seconds: 8),
      );
      expect(server.updates, isEmpty);
      await books.delete(paired.id);
      expect(await books.findById(audio.id), isNotNull);
    });
    test(
      'requires primary ebook and download permission, rejects truncated data',
      () async {
        server.ebook = null;
        await expectLater(get(), throwsA(EbookFailure.absent));
        server.ebook = epubConversionFixture();
        server.ebookName = '../other.epub';
        await expectLater(get(), throwsA(EbookFailure.unsupported));
        server.ebookName = 'Pair.epub';
        server.ebookStatus = 403;
        await expectLater(
          get(),
          throwsA(
            isA<MansouRequestException>().having(
              (e) => e.statusCode,
              'status',
              403,
            ),
          ),
        );
        server.ebookStatus = 200;
        server.ebookSize = server.ebook!.length + 1;
        await expectLater(get(), throwsA(RemoteFileFailure.changed));
        expect(await books.listPublications(), hasLength(1));
      },
    );
    for (final change in ['cancel', 'revision', 'credential', 'removed']) {
      test('rejects late completion after $change', () async {
        server.downloadStarted = Completer();
        server.waitDownload = Completer();
        final result = expectLater(
          get(),
          throwsA(switch (change) {
            'cancel' => isA<MansouImportCancelled>(),
            'credential' => AudioSyncFailure.changed,
            _ => RemoteFileFailure.changed,
          }),
        );
        await server.downloadStarted!.future;
        switch (change) {
          case 'cancel':
            token.isCancelled = true;
          case 'revision':
            server.ebookRevision++;
          case 'credential':
            await tokens.save(source.id, 'other');
          case 'removed':
            await books.delete(audio.id);
        }
        server.waitDownload!.complete();
        await result;
        expect(await books.findByAssetLocation(ebookOrigin(audio)!), isNull);
      });
    }
  });

  group('offline listening sessions', () {
    late AudiobookshelfSessions sessions;
    late List<AudioTrack> queue;
    final store = SharedPreferencesListeningStore();
    int clock = 0;
    AudiobookshelfSessions create() => AudiobookshelfSessions(
      store,
      books,
      tracks,
      client,
      monotonic: () => clock,
    );
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final saved = await importer.acquire(book, MansouImportCancellation());
      queue = await tracks.list(saved.id);
      server.requests.clear();
      clock = 0;
      sessions = create();
    });
    tearDown(() => sessions.dispose());

    void event(
      int seconds,
      int position, {
      int index = 1,
      AudioPlaybackStatus status = AudioPlaybackStatus.playing,
    }) {
      clock = seconds * 1000000;
      sessions.observe(
        AudioPlayback(
          track: queue[index],
          status: status,
          position: Duration(seconds: position),
          rate: 2,
        ),
      );
    }

    test('no reporting or queued history without consent', () async {
      event(0, 0);
      event(4, 8, status: AudioPlaybackStatus.paused);
      await sessions.flush();
      expect(server.requests, isEmpty);
      expect(await store.pending(), isEmpty);
    });
    test(
      'counts elapsed listening, excludes stalls and maps second track',
      () async {
        await sessions.configure(source, 'test-token');
        event(0, 2);
        event(3, 8);
        event(10, 8);
        event(12, 12, status: AudioPlaybackStatus.paused);
        await sessions.flush();
        final sent = server.sessions.single;
        expect(sent['timeListening'], 5);
        expect(sent['startTime'], 62);
        expect(sent['currentTime'], 72);
        expect(sent['duration'], 120);
        expect(await store.pending(), isEmpty);
        expect(server.updates, isEmpty);
      },
    );
    test(
      'revocation invalidates a playing interval even after re-enabling',
      () async {
        await sessions.configure(source, 'test-token');
        event(0, 0);
        event(16, 32);
        await sessions.flush();
        expect(await store.pending(), hasLength(1));
        await sessions.configure(source, null);
        await sessions.configure(source, 'test-token');
        event(20, 40, status: AudioPlaybackStatus.paused);
        await sessions.flush();
        expect(server.sessions, isEmpty);
        expect(await store.pending(), isEmpty);
      },
    );
    test('network failure queues both tracks and retries in order', () async {
      await sessions.configure(source, 'test-token');
      server.failSessions = true;
      event(0, 50, index: 0);
      event(5, 60, index: 0, status: AudioPlaybackStatus.completed);
      await sessions.flush();
      event(6, 0);
      event(9, 6, status: AudioPlaybackStatus.paused);
      await sessions.flush();
      expect(await store.pending(), hasLength(2));
      server.failSessions = false;
      await sessions.flush();
      expect(server.sessions.map((s) => s['currentTime']), [60, 66]);
      expect(server.sessions.map((s) => s['timeListening']), [5, 3]);
      expect(await store.pending(), isEmpty);
    });
    test('restart sends checkpoint only after playback is gone', () async {
      await sessions.configure(source, 'test-token');
      event(0, 0);
      event(17, 34);
      await sessions.flush();
      expect(server.sessions, isEmpty);
      final saved = (await store.pending()).single;
      final recovered = create();
      addTearDown(recovered.dispose);
      await recovered.flush();
      expect(server.sessions.single['id'], saved.id);
      expect(server.sessions.single['timeListening'], 17);
      expect(await store.pending(), isEmpty);
    });
    test('wrong acknowledgement retries the same UUID after restart', () async {
      await sessions.configure(source, 'test-token');
      server.acknowledgeSession = false;
      event(0, 0);
      event(5, 10, status: AudioPlaybackStatus.paused);
      await sessions.flush();
      final pending = (await store.pending()).single;
      expect(pending.data.toString(), isNot(contains('test-token')));
      expect(server.sessions.single['id'], pending.id);
      sessions.dispose();
      sessions = create();
      server.acknowledgeSession = true;
      await sessions.flush();
      expect(server.sessions.last, server.sessions.first);
      expect(await store.pending(), isEmpty);
    });
    test(
      'offline recovery cannot send to a different account or after opt-out',
      () async {
        await sessions.configure(source, 'test-token');
        tokens.failLoad = true;
        event(0, 0);
        event(3, 6, status: AudioPlaybackStatus.paused);
        await sessions.flush();
        expect(await store.pending(), hasLength(1));
        tokens.failLoad = false;
        await tokens.save(source.id, 'new-token');
        await sessions.flush();
        expect(server.requests, isEmpty);
        await sessions.configure(source, null);
        await tokens.save(source.id, 'test-token');
        await sessions.flush();
        expect(await store.pending(), isEmpty);
        expect(server.requests, isEmpty);
      },
    );
    test(
      'ahead server position and reordered timeline prevent writes',
      () async {
        await sessions.configure(source, 'test-token');
        server.progress = {
          'id': 'p',
          'libraryItemId': 'item-1',
          'mediaItemType': 'book',
          'duration': 120,
          'lastUpdate': 1,
          'currentTime': 90,
          'isFinished': false,
        };
        event(0, 0);
        event(5, 10, status: AudioPlaybackStatus.paused);
        await sessions.flush();
        expect(server.sessions, isEmpty);
        server.progress = null;
        server.reverseTimeline = true;
        await sessions.flush();
        expect(server.sessions, isEmpty);
        server.reverseTimeline = false;
        await sessions.flush();
        expect(server.sessions.single['currentTime'], 70);
      },
    );
  });

  group('manual playback sync', () {
    late Publication saved;
    late List<AudioTrack> queue;
    late AudiobookshelfProgressSync sync;
    late MansouImportCancellation cancel;
    late bool playing;
    void remote(double seconds, {bool finished = false}) {
      server.progress = {
        'id': 'p',
        'libraryItemId': 'item-1',
        'mediaItemType': 'book',
        'duration': 120,
        'lastUpdate': 10,
        'currentTime': seconds,
        'isFinished': finished,
      };
    }

    Future<void> local(int index, int ms) => tracks.saveProgress(
      queue[index].id,
      revision: queue[index].revision,
      position: Duration(milliseconds: ms),
      duration: queue[index].duration,
      rate: 1.25,
    );
    setUp(() async {
      playing = false;
      cancel = MansouImportCancellation();
      saved = await importer.acquire(book, cancel);
      queue = await tracks.list(saved.id);
      sync = AudiobookshelfProgressSync(
        books: books,
        tracks: tracks,
        inspector: _Inspector(),
        client: client,
        transaction: (action) => database.transaction(action),
        playerOpen: (_) async => playing,
      );
    });
    test(
      'missing remote is not zero, upload maps second track and reads back',
      () async {
        await local(1, 5150);
        final preview = await sync.preview(saved.id, cancel);
        expect(preview.server, isNull);
        expect(preview.canAdopt, isFalse);
        expect(preview.local!.timeMs, 65150);
        expect(server.updates, isEmpty);
        await sync.confirm(preview, upload: true, cancel: cancel);
        expect(server.updates.single['currentTime'], 65.15);
        expect(server.updates.single.containsKey('isFinished'), isFalse);
        expect(server.updates.single['markAsFinishedTimeRemaining'], 0);
        expect((await sync.preview(saved.id, cancel)).same, isTrue);
      },
    );
    test('boundary resumes on next track at zero and retains rate', () async {
      await local(1, 7000);
      await local(0, 2150);
      remote(60);
      final preview = await sync.preview(saved.id, cancel);
      expect(preview.server!.index, 1);
      await sync.confirm(preview, upload: false, cancel: cancel);
      final result = (await tracks.resumeTrack(saved.id))!;
      expect(result.id, queue[1].id);
      expect(result.position, Duration.zero);
      expect(result.rate, 1.25);
      expect(server.updates, isEmpty);
      expect(
        (await tracks.find(queue.first.id))!.position.inMilliseconds,
        2150,
      );
    });
    test('finished server position maps to final track end', () async {
      remote(119, finished: true);
      await sync.confirm(
        await sync.preview(saved.id, cancel),
        upload: false,
        cancel: cancel,
      );
      final track = (await tracks.resumeTrack(saved.id))!;
      expect(track.id, queue.last.id);
      expect(track.position, track.duration);
    });
    test('changed remote or local position invalidates confirmation', () async {
      await local(0, 1000);
      remote(65);
      final shown = await sync.preview(saved.id, cancel);
      remote(66);
      await expectLater(
        sync.confirm(shown, upload: true, cancel: cancel),
        throwsA(AudioSyncFailure.changed),
      );
      final next = await sync.preview(saved.id, cancel);
      await local(0, 8000);
      await expectLater(
        sync.confirm(next, upload: false, cancel: cancel),
        throwsA(AudioSyncFailure.changed),
      );
      expect((await tracks.resumeTrack(saved.id))!.position.inSeconds, 8);
      expect(server.updates, isEmpty);
    });
    test(
      'reorder, changed bytes, player and cancellation block writes',
      () async {
        await local(0, 3100);
        final shown = await sync.preview(saved.id, cancel);
        playing = true;
        await expectLater(
          sync.confirm(shown, upload: true, cancel: cancel),
          throwsA(AudioSyncFailure.playerOpen),
        );
        playing = false;
        server.reverseTimeline = true;
        await expectLater(
          sync.preview(saved.id, cancel),
          throwsA(AudioSyncFailure.unsupported),
        );
        server.reverseTimeline = false;
        server.changed = true;
        await expectLater(
          sync.confirm(shown, upload: true, cancel: cancel),
          throwsA(AudioSyncFailure.changed),
        );
        server.changed = false;
        cancel.isCancelled = true;
        await expectLater(
          sync.confirm(shown, upload: true, cancel: cancel),
          throwsA(isA<MansouImportCancelled>()),
        );
        expect(server.updates, isEmpty);
      },
    );
    test('parallel confirmation cannot upload twice', () async {
      await local(1, 5200);
      final shown = await sync.preview(saved.id, cancel);
      server.downloadStarted = Completer<void>();
      server.waitDownload = Completer<void>();
      final first = sync.confirm(shown, upload: true, cancel: cancel);
      await server.downloadStarted!.future;
      await expectLater(
        sync.confirm(shown, upload: true, cancel: cancel),
        throwsA(AudioSyncFailure.changed),
      );
      server.waitDownload!.complete();
      await first;
      expect(server.updates, hasLength(1));
    });
    test('mismatched item, invalid duration and out-of-range position are not adopted', () async {
      remote(61);
      server.progress!['libraryItemId'] = 'different';
      await expectLater(
        sync.preview(saved.id, cancel),
        throwsA(AudioSyncFailure.unsupported),
      );
      remote(61);
      server.progress!['duration'] = 121;
      await expectLater(
        sync.preview(saved.id, cancel),
        throwsA(AudioSyncFailure.unsupported),
      );
      remote(121);
      await expectLater(
        sync.preview(saved.id, cancel),
        throwsA(AudioSyncFailure.unsupported),
      );
      expect(server.updates, isEmpty);
    });
    test(
      'local content change rejects adoption without changing the clock',
      () async {
        await local(1, 5000);
        remote(20);
        final shown = await sync.preview(saved.id, cancel);
        await File.fromUri(queue.first.location!).writeAsBytes([0]);
        await expectLater(
          sync.confirm(shown, upload: false, cancel: cancel),
          throwsA(AudioSyncFailure.changed),
        );
        expect((await tracks.resumeTrack(saved.id))!.position.inSeconds, 5);
      },
    );
    test('credential rotation invalidates pending approval', () async {
      await local(0, 2100);
      final shown = await sync.preview(saved.id, cancel);
      await tokens.save(source.id, 'new');
      await expectLater(
        sync.confirm(shown, upload: true, cancel: cancel),
        throwsA(AudioSyncFailure.changed),
      );
      expect(server.updates, isEmpty);
    });
    test('uncertain response cannot trigger automatic retries', () async {
      await local(0, 3100);
      final shown = await sync.preview(saved.id, cancel);
      server.failAfterPatch = true;
      await expectLater(
        sync.confirm(shown, upload: true, cancel: cancel),
        throwsA(AudioSyncFailure.unconfirmed),
      );
      expect((await sync.preview(saved.id, cancel)).same, isTrue);
      expect(server.updates, hasLength(1));
    });
  });

  for (final fallback in [false, true]) {
    test(
      'series maps through catalog and real cover persists offline fallback=$fallback',
      () async {
        final cover = audioCoverFixture();
        server.seriesName = 'Saga';
        server.seriesNumber = '2.5';
        server.failCover = fallback;
        server.coverBytes = cover;
        server.audioBytes[1] = audioTagFixture(cover: cover, title: 'One');
        server.audioBytes[2] = audioTagFixture(title: 'Two');
        final details = await client.details(book, MansouImportCancellation());
        expect(details.series, 'Saga');
        expect(details.seriesNumber, '2.5');
        expect((await CatalogLibrary(books).add(details)).series, 'Saga');
        final files = _Files(directory);
        final withCovers = LocalAudiobookshelfImporter(
          client: client,
          database: database,
          publications: books,
          tracks: tracks,
          assets: files,
          inspector: _Inspector(),
          metadataReader: const EmbeddedAudioMetadataReader(),
          covers: PublicationCoverStore(files),
        );
        final imported = await withCovers.acquire(
          book,
          MansouImportCancellation(),
        );
        expect(imported.series, 'Saga');
        expect(imported.seriesNumber, '2.5');
        final saved = imported.assets.singleWhere(
          (a) => a.kind == PublicationAssetKind.coverImage,
        );
        expect(await File.fromUri(saved.location).readAsBytes(), cover);
        expect(
          server.requests.where((path) => path.contains('/cover')),
          hasLength(1),
        );
        final before = await directory.list().length;
        await withCovers.acquire(book, MansouImportCancellation());
        expect(await directory.list().length, before);
        expect(
          server.requests.where((path) => path.contains('/cover')),
          hasLength(1),
        );
      },
    );
  }

  test('authenticated libraries, paging, compact search and ordered details preserve prefix', () async {
    final cancellation = MansouImportCancellation();
    expect((await client.libraries(source, cancellation)).map((l) => l.id), [
      'library-1',
    ]);
    final page = await client.browse(source, 'library-1', cancellation);
    expect(page.next, 1);
    expect(page.books.single.audioTracks.map((t) => t.key), [
      'file-1',
      'file-2',
    ]);
    expect(
      (await client.search(source, 'hello 中文', cancellation)).single.key,
      book.key,
    );
    final details = await client.details(book, cancellation);
    expect(
      details.audioTracks.first.acquisition.href.path,
      '/abs/api/items/item-1/file/file-1/download',
    );
    expect(server.requests.every((r) => r.startsWith('GET /abs/api/')), isTrue);
    expect(server.requests.any((r) => r.contains('expanded=1')), isTrue);
    await tokens.save(source.id, 'wrong');
    await expectLater(
      client.libraries(source, cancellation),
      throwsA(isA<MansouRequestException>()),
    );
  });

  test(
    'unsupported, malformed and mismatched items keep download unavailable',
    () async {
      server.unsupported = true;
      expect(
        (await client.browse(
          source,
          'library-1',
          MansouImportCancellation(),
        )).books,
        isEmpty,
      );
      await expectLater(
        client.details(book, MansouImportCancellation()),
        throwsFormatException,
      );
      server.malformed = true;
      await expectLater(
        client.details(book, MansouImportCancellation()),
        throwsFormatException,
      );
    },
  );

  test('multi-track import, stable identity, repeated repair and clocks use one transaction', () async {
    final first = await importer.acquire(book, MansouImportCancellation());
    expect(first.source.kind, LibrarySourceKind.audiobookshelf);
    final saved = await tracks.list(first.id);
    expect(saved.length, 2);
    expect(saved.first.isPrimary, isTrue);
    expect(
      first.assets
          .where((a) => a.kind == PublicationAssetKind.managedFile)
          .length,
      1,
    );
    await tracks.saveProgress(
      saved.last.id,
      revision: saved.last.revision,
      position: const Duration(seconds: 17),
      duration: saved.last.duration,
      rate: 1.5,
    );
    final restored = catalogBookFromPublication(
      (await books.findById(first.id))!,
    )!;
    expect(restored.identity, book.identity);
    await File.fromUri(saved.first.location!).delete();
    final second = await importer.acquire(restored, MansouImportCancellation());
    final repaired = await tracks.list(second.id);
    expect(second.id, first.id);
    expect(repaired.map((t) => t.id), saved.map((t) => t.id));
    expect(repaired.last.position.inSeconds, 17);
    expect(repaired.last.rate, 1.5);
    expect((await directory.list().toList()).length, 2);
  });

  test(
    'failed second file removes staged assets and retry reuses metadata',
    () async {
      server.failDownload = 2;
      await expectLater(
        importer.acquire(book, MansouImportCancellation()),
        throwsA(isA<MansouRequestException>()),
      );
      final metadata = (await books.listPublications()).single;
      expect(metadata.assets.any((a) => a.kind.isReadableLocalFile), isFalse);
      expect(await directory.list().toList(), isEmpty);
      server.failDownload = null;
      final retry = await importer.acquire(book, MansouImportCancellation());
      expect(retry.id, metadata.id);
      expect((await tracks.list(retry.id)).length, 2);
    },
  );

  test(
    'truncated HTTP audio rolls back staged files and retries cleanly',
    () async {
      server.truncateDownload = 2;
      await expectLater(
        importer.acquire(book, MansouImportCancellation()),
        throwsA(anything),
      );
      expect(await directory.list().toList(), isEmpty);
      server.truncateDownload = null;
      expect(
        await importer.acquire(book, MansouImportCancellation()),
        isA<Publication>(),
      );
    },
  );

  test('source save failure restores prior secure token and source removal protects books', () async {
    final sources = DriftLibrarySourceRepository(database);
    final manager = AudiobookshelfSourceManager(sources, tokens, books);
    final configured = await manager.save(
      server.endpoint.toString(),
      'test-token',
    );
    await database.customStatement(
      "CREATE TRIGGER fail_source BEFORE INSERT ON stored_library_sources BEGIN SELECT RAISE(ABORT, 'source failure'); END",
    );
    await expectLater(
      manager.save(
        server.endpoint.toString(),
        'replacement',
        previous: configured,
      ),
      throwsA(anything),
    );
    expect(await tokens.load(configured.id), 'test-token');
    await database.customStatement('DROP TRIGGER fail_source');
    await books.save(
      Publication(
        id: 'protected',
        source: configured,
        title: 'Protected',
        format: PublicationFormat.audio,
      ),
    );
    await expectLater(manager.remove(configured), throwsStateError);
    expect(await tokens.load(configured.id), 'test-token');
  });

  test(
    'removed server track retains the complete existing audiobook',
    () async {
      final result = await importer.acquire(book, MansouImportCancellation());
      server.omitSecond = true;
      await expectLater(
        importer.acquire(book, MansouImportCancellation()),
        throwsStateError,
      );
      expect((await tracks.list(result.id)).length, 2);
      expect((await directory.list().toList()).length, 2);
    },
  );

  test(
    'deletion during transfer cannot recreate a removed publication',
    () async {
      final result = await importer.acquire(book, MansouImportCancellation());
      server.downloadStarted = Completer<void>();
      server.waitDownload = Completer<void>();
      final expectation = expectLater(
        importer.acquire(book, MansouImportCancellation()),
        throwsStateError,
      );
      await server.downloadStarted!.future;
      await books.delete(result.id);
      server.waitDownload!.complete();
      await expectation;
      expect(await books.findById(result.id), isNull);
      expect((await directory.list().toList()).length, 2);
    },
  );

  test('revised remote content preserves prior files and clocks', () async {
    final result = await importer.acquire(book, MansouImportCancellation());
    final old = await tracks.list(result.id);
    server.changed = true;
    await expectLater(
      importer.acquire(book, MansouImportCancellation()),
      throwsStateError,
    );
    expect((await tracks.list(result.id)).first.location, old.first.location);
    expect((await directory.list().toList()).length, 2);
  });

  test(
    'cancelled transfer cleans files, releases same-book exclusion and retries',
    () async {
      server.downloadStarted = Completer<void>();
      server.waitDownload = Completer<void>();
      final cancellation = MansouImportCancellation();
      final pending = importer.acquire(book, cancellation);
      final expectation = expectLater(pending, throwsA(anything));
      await server.downloadStarted!.future;
      await expectLater(
        importer.acquire(book, MansouImportCancellation()),
        throwsStateError,
      );
      cancellation.isCancelled = true;
      await expectation;
      expect(await directory.list().toList(), isEmpty);
      server.waitDownload!.complete();
      expect(
        await importer.acquire(book, MansouImportCancellation()),
        isA<Publication>(),
      );
    },
  );

  test(
    'redirected file is rejected and does not forward credentials',
    () async {
      server.redirect = true;
      await expectLater(
        importer.acquire(book, MansouImportCancellation()),
        throwsA(isA<MansouRequestException>()),
      );
      expect(await directory.list().toList(), isEmpty);
    },
  );

  test(
    'transaction failure retains metadata and removes downloaded files',
    () async {
      await CatalogLibrary(books)
          .add(await client.details(book, MansouImportCancellation()));
      await database.customStatement(
        "CREATE TRIGGER fail_abs BEFORE INSERT ON stored_audio_tracks BEGIN SELECT RAISE(ABORT, 'acceptance failure'); END",
      );
      await expectLater(
        importer.acquire(book, MansouImportCancellation()),
        throwsA(anything),
      );
      final metadata = (await books.listPublications()).single;
      expect(metadata.assets.any((a) => a.kind.isReadableLocalFile), isFalse);
      expect(await tracks.list(metadata.id), isEmpty);
      expect(await directory.list().toList(), isEmpty);
      await database.customStatement('DROP TRIGGER fail_abs');
      expect(
        await importer.acquire(book, MansouImportCancellation()),
        isA<Publication>(),
      );
    },
  );

  test('server settings normalize paths and protect credentials', () async {
    final sources = DriftLibrarySourceRepository(database);
    final manager = AudiobookshelfSourceManager(sources, tokens, books);
    final configured = await manager.save(
      '${server.endpoint}api/',
      'test-token',
      name: 'Audio',
    );
    expect(configured.endpoint, server.endpoint);
    expect(await tokens.load(configured.id), 'test-token');
    await expectLater(
      manager.save(server.endpoint.toString(), 'test-token'),
      throwsA(isA<AudiobookshelfSourceAlreadyExists>()),
    );
    await expectLater(
      manager.save('http://user:password@host/', 'token'),
      throwsFormatException,
    );
    await expectLater(
      manager.save('http://host/?token=secret', 'token'),
      throwsFormatException,
    );
    await expectLater(manager.save('http://host/', ''), throwsFormatException);
    await manager.remove(configured);
    expect(await tokens.load(configured.id), isNull);
    expect(await sources.listSources(), isEmpty);
  });
}
