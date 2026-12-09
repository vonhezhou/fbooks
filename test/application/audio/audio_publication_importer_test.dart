import 'package:fbooks/application/audio/audio_publication_tracks.dart';
import 'package:fbooks/application/audio/audio_metadata.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/audio/audio_publication_importer.dart';
import 'package:fbooks/application/audio/audio_metadata_refresh.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/data/audio/audio_publication_inspector.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/data/audio/embedded_audio_metadata_reader.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/audio_metadata_fixture.dart';

class _Files implements ManagedAssetStore {
  _Files(this.root);
  final Directory root;
  bool failCover = false;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    if (failCover && fileName.endsWith('.png')) {
      throw const FileSystemException('Storage unavailable');
    }
    final file = File('${root.path}/$assetId-${fileName.split('/').last}');
    await file.create(recursive: true);
    await bytes.cast<List<int>>().pipe(file.openWrite());
    return file.uri;
  }

  @override
  Future<void> delete(Uri location) async {
    await File.fromUri(location).delete();
  }
}

class _Inspector implements AudioFileInspector {
  @override
  Future<Duration> inspect(Uri location) async => const Duration(seconds: 60);
  @override
  Future<String> revision(Uri location) async =>
      (await sha256.bind(File.fromUri(location).openRead()).first).toString();
  @override
  Future<bool> supportsSeeking(Uri location) async => true;
}

class _DelayedReader implements AudioMetadataReader {
  final started = Completer<void>();
  final release = Completer<void>();
  @override
  Future<AudioMetadata> read(Uri file) async {
    final result = await const EmbeddedAudioMetadataReader().read(file);
    started.complete();
    await release.future;
    return result;
  }
}

void main() {
  late Directory root;
  late LocalDatabase db;
  late DriftPublicationRepository books;
  late DriftAudioTrackRepository tracks;
  late _Files files;
  late LocalPublicationImporter importer;
  late AudioMetadataRefresh refresh;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('audio-book-import-');
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    books = DriftPublicationRepository(db);
    tracks = DriftAudioTrackRepository(db);
    files = _Files(Directory('${root.path}/managed'));
    const reader = EmbeddedAudioMetadataReader();
    final inspector = _Inspector();
    final covers = PublicationCoverStore(files);
    importer = LocalPublicationImporter(
      books,
      files,
      publicationCoverStore: covers,
      publicationFormatInspector: AudioPublicationInspector(
        inspector,
        metadataReader: reader,
      ),
      audioImporter: () => AudioPublicationImporter(
        publications: books,
        tracks: tracks,
        inspector: inspector,
        transaction: (action) => db.transaction(action),
      ),
    );
    refresh = AudioMetadataRefresh(
      publications: books,
      reader: reader,
      tracks: tracks,
      covers: covers,
      files: files,
      transaction: (action) => db.transaction(action),
    );
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });
  Future<LocalPublicationCandidate> candidate(
    String name, {
    int track = 1,
    String title = 'Chapter',
    String? album = 'Book',
    String author = 'Author',
    String seriesNumber = '1',
    bool cover = true,
  }) async {
    final file = await File('${root.path}/$name.mp3').writeAsBytes(
      audioTagFixture(
        title: title,
        album: album,
        author: author,
        seriesNumber: seriesNumber,
        track: track,
        cover: cover ? audioCoverFixture() : null,
      ),
    );
    return LocalPublicationCandidate(fileName: '$name.mp3', location: file.uri);
  }

  test('explicit separate import overrides matching album metadata', () async {
    final result = await importer.importCandidates([
      await candidate('one', track: 1),
      await candidate('two', track: 2),
    ], groupAudioByMetadata: false);
    expect(result.imported, hasLength(2));
    expect(await books.listPublications(), hasLength(2));
    for (final book in result.imported) {
      expect(await tracks.list(book.id), hasLength(1));
    }
  });

  test('same explicit book imports as ordered tracks with real artwork and keeps clocks on duplicate', () async {
    final result = await importer.importCandidates([
      await candidate('two', track: 2, title: '第二章'),
      await candidate('one', track: 1, title: '第一章'),
    ]);
    final book = result.imported.single;
    expect(book.title, 'Book');
    expect(book.series, 'Series');
    expect(book.seriesNumber, '1');
    expect(await books.listPublications(), hasLength(1));
    final ordered = await tracks.list(book.id);
    expect(ordered.map((t) => t.title), ['第一章', '第二章']);
    expect(ordered.map((t) => t.order), [1, 2]);
    expect(
      book.assets.where((a) => a.kind == PublicationAssetKind.coverImage),
      hasLength(1),
    );
    await tracks.saveProgress(
      ordered.first.id,
      revision: ordered.first.revision,
      position: const Duration(seconds: 17),
      duration: ordered.first.duration,
      rate: 1.25,
    );
    final before = await files.root.list().length;
    final duplicate = await importer.importCandidates([
      await candidate('copy', track: 1, title: '第一章'),
    ]);
    expect(duplicate.duplicates, hasLength(1));
    expect(await files.root.list().length, before);
    expect(
      (await tracks.list(book.id)).first.position,
      const Duration(seconds: 17),
    );
    expect((await tracks.list(book.id)).first.rate, 1.25);
    await AudioPublicationTracks(
      publications: books,
      tracks: tracks,
      inspector: _Inspector(),
      refreshMetadata: refresh.refresh,
    ).prepare(book.id);
    expect((await tracks.list(book.id)).map((t) => t.title), ['第一章', '第二章']);
    expect(
      (await tracks.list(book.id)).first.position,
      const Duration(seconds: 17),
    );
  });
  test(
    'concurrent tracks commit into one explicit book without losing assets',
    () async {
      final first = await candidate('concurrent-one', track: 1);
      final second = await candidate('concurrent-two', track: 2);
      await Future.wait([
        importer.importCandidates([first]),
        importer.importCandidates([second]),
      ]);
      final book = (await books.listPublications()).single;
      expect(await tracks.list(book.id), hasLength(2));
      final owned = book.assets
          .where((a) => a.kind.isManagedByFbooks)
          .map((a) => a.location)
          .toSet();
      expect(await files.root.list().length, owned.length);
    },
  );

  test('different author or series volume stays separate; absent album never guesses by filename', () async {
    await importer.importCandidates([
      await candidate('one'),
      await candidate('other-author', author: 'Other'),
      await candidate('volume-two', seriesNumber: '2'),
      await candidate('untagged-1', album: null),
      await candidate('untagged-2', album: null, track: 2),
    ]);
    expect(await books.listPublications(), hasLength(5));
  });
  test('database rejection rolls back new book and staged files, then permits recovery', () async {
    await importer.importCandidates([await candidate('one')]);
    final before = await files.root.list().length;
    await db.customStatement(
      "CREATE TRIGGER reject_audio BEFORE INSERT ON stored_audio_tracks WHEN NEW.title = 'bad' BEGIN SELECT RAISE(ABORT, 'test disk failure'); END",
    );
    final bad = await candidate('bad', title: 'bad', seriesNumber: '2');
    await expectLater(importer.importCandidates([bad]), throwsA(anything));
    expect(await books.listPublications(), hasLength(1));
    expect(await files.root.list().length, before);
    await db.customStatement('DROP TRIGGER reject_audio');
    expect((await importer.importCandidates([bad])).imported, hasLength(1));
  });
  test(
    'failed added track preserves existing book assets and progress',
    () async {
      final book = (await importer.importCandidates([await candidate('one')]))
          .imported
          .single;
      final track = (await tracks.list(book.id)).single;
      await tracks.saveProgress(
        track.id,
        revision: track.revision,
        position: const Duration(seconds: 11),
        duration: track.duration,
        rate: 1,
      );
      final before = await files.root.list().length;
      await db.customStatement(
        "CREATE TRIGGER reject_audio BEFORE INSERT ON stored_audio_tracks BEGIN SELECT RAISE(ABORT, 'test write failure'); END",
      );
      await expectLater(
        importer.importCandidates([await candidate('bad', track: 2)]),
        throwsA(anything),
      );
      expect(await tracks.list(book.id), hasLength(1));
      expect(
        (await tracks.find(track.id))!.position,
        const Duration(seconds: 11),
      );
      expect(await files.root.list().length, before);
      for (final a in (await books.findById(
        book.id,
      ))!.assets.where((a) => a.kind.isReadableLocalFile)) {
        expect(await File.fromUri(a.location).exists(), true);
      }
    },
  );
  test('legacy book refresh stores embedded cover and series while preserving user title and clocks', () async {
    final file = await candidate('legacy');
    final legacy = LocalPublicationImporter(books, files);
    final snapshot = (await legacy.importCandidates([file])).imported.single;
    // 使用真实仓储创建带用户覆盖的旧书；显式空系列也必须保持。
    await books.delete(snapshot.id);
    await books.save(
      Publication(
        id: snapshot.id,
        source: snapshot.source,
        title: snapshot.title,
        format: snapshot.format,
        assets: snapshot.assets,
        userMetadata: PublicationMetadataOverrides(
          values: {
            PublicationMetadataField.title: 'My title',
            PublicationMetadataField.series: null,
          },
        ),
      ),
    );
    final primary = snapshot.assets.firstWhere(
      (a) => a.kind == PublicationAssetKind.managedFile,
    );
    final inspector = _Inspector();
    final oldTrack = await tracks.attachPrimary(
      AudioTrack(
        id: '${snapshot.id}:primary-audio',
        publicationId: snapshot.id,
        assetId: primary.id,
        location: primary.location,
        title: 'Original track',
        duration: const Duration(seconds: 60),
        revision: await inspector.revision(primary.location),
        order: 7,
        isPrimary: true,
      ),
    );
    await tracks.saveProgress(
      oldTrack.id,
      revision: oldTrack.revision,
      position: const Duration(seconds: 23),
      duration: oldTrack.duration,
      rate: 1.5,
    );
    await refresh.refresh(snapshot.id);
    final updated = (await books.findById(snapshot.id))!;
    expect(updated.title, 'My title');
    final kept = (await tracks.find(oldTrack.id))!;
    expect(kept.position, const Duration(seconds: 23));
    expect(kept.rate, 1.5);
    expect(kept.order, 7);
    expect(kept.title, 'Original track');
    expect(updated.series, isNull);
    expect(updated.withoutMetadataOverrides().series, 'Series');
    expect(
      updated.assets.where((a) => a.kind == PublicationAssetKind.coverImage),
      hasLength(1),
    );
    final before = await files.root.list().length;
    await refresh.refresh(snapshot.id);
    expect(await files.root.list().length, before);
  });
  test(
    'deletion during optional metadata read cannot recreate an old book',
    () async {
      final old = (await LocalPublicationImporter(
        books,
        files,
      ).importCandidates([await candidate('legacy')])).imported.single;
      final before = await files.root.list().length;
      final reader = _DelayedReader();
      final operation = AudioMetadataRefresh(
        publications: books,
        tracks: tracks,
        reader: reader,
        covers: PublicationCoverStore(files),
        files: files,
        transaction: (action) => db.transaction(action),
      ).refresh(old.id);
      await reader.started.future;
      await books.delete(old.id);
      reader.release.complete();
      await expectLater(operation, throwsA(isA<StateError>()));
      expect(await books.listPublications(), isEmpty);
      expect(await files.root.list().length, before);
    },
  );

  test('cover save failure leaves no partial book or primary file', () async {
    files.failCover = true;
    await expectLater(
      importer.importCandidates([await candidate('one')]),
      throwsA(isA<FileSystemException>()),
    );
    expect(await books.listPublications(), isEmpty);
    expect(await files.root.list().length, 0);
    files.failCover = false;
    expect(
      (await importer.importCandidates([await candidate('one')])).imported,
      hasLength(1),
    );
  });
}
