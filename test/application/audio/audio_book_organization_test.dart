import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/audio/audio_book_batch_importer.dart';
import 'package:fbooks/application/audio/audio_publication_tracks.dart';
import 'package:fbooks/application/audio/local_audio_importer.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/data/audio/drift_audio_organization_repository.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/data/audio/embedded_audio_metadata_reader.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/audio/audio_organization_repository.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

class _Files implements ManagedAssetStore {
  _Files(this.root);
  final Directory root;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final file = File('${root.path}/$assetId-$fileName');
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
  Future<Duration> inspect(Uri file) async {
    if (await File.fromUri(file).readAsString() == 'invalid') {
      throw const FormatException('Invalid audio');
    }
    return const Duration(seconds: 60);
  }

  @override
  Future<String> revision(Uri file) async =>
      (await sha256.bind(File.fromUri(file).openRead()).first).toString();
  @override
  Future<bool> supportsSeeking(Uri file) async => true;
}

void main() {
  late Directory root;
  late LocalDatabase db;
  late DriftPublicationRepository books;
  late DriftAudioTrackRepository tracks;
  late DriftAudioOrganizationRepository organizer;
  late AudioBookBatchImporter importer;
  late AudioPublicationTracks preparation;
  Future<void> Function()? beforeCommit;
  setUp(() async {
    beforeCommit = null;
    root = await Directory.systemTemp.createTemp('audio-organization-');
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    books = DriftPublicationRepository(db);
    tracks = DriftAudioTrackRepository(db);
    organizer = DriftAudioOrganizationRepository(db);
    preparation = AudioPublicationTracks(
      publications: books,
      tracks: tracks,
      inspector: _Inspector(),
    );
    final files = _Files(Directory('${root.path}/managed'));
    importer = AudioBookBatchImporter(
      publications: books,
      tracks: tracks,
      importer: LocalAudioImporter(
        tracks: tracks,
        files: files,
        inspector: _Inspector(),
      ),
      metadata: const EmbeddedAudioMetadataReader(),
      covers: PublicationCoverStore(files),
      prepareTarget: (id) async {
        await preparation.prepare(id);
      },
      transaction: (action) async {
        await beforeCommit?.call();
        await db.transaction(action);
      },
    );
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });
  Future<AudioImportCandidate> candidate(String name, [String? content]) async {
    final file = await File('${root.path}/$name.mp3')
        .writeAsString(content ?? name);
    return AudioImportCandidate(file.uri, '$name.mp3');
  }

  Future<void> progress(AudioTrack track) => tracks.saveProgress(
    track.id,
    revision: track.revision,
    position: const Duration(seconds: 17),
    duration: track.duration,
    rate: 1.5,
  );

  test('untagged files form one explicitly named book and append without resetting clocks', () async {
    final one = await candidate('01');
    final two = await candidate('02');
    final book = await importer.import([two, one], title: '大奉打更人');
    final before = await tracks.list(book.id);
    expect(before.map((t) => t.title), ['02', '01']);
    expect(before.where((t) => t.isPrimary), hasLength(1));
    expect((await books.findById(book.id))!.title, '大奉打更人');
    await progress(before.first);
    await importer.import([one, await candidate('03')], targetId: book.id);
    final after = await tracks.list(book.id);
    expect(await books.listPublications(), hasLength(1));
    expect(after.map((t) => t.title), ['02', '01', '03']);
    expect(after.first.position, const Duration(seconds: 17));
    expect(after.first.rate, 1.5);
    expect(after.first.id, before.first.id);
    expect(
      (await DriftReadingProgressRepository(db).load(book.id))!.progression,
      closeTo(17 / 180, 0.000001),
    );
    expect(await Directory('${root.path}/managed').list().length, 3);
  });

  test(
    'invalid later audio cleans the whole staged batch and creates no book',
    () async {
      await expectLater(
        importer.import([
          await candidate('valid'),
          await candidate('bad', 'invalid'),
        ], title: 'Book'),
        throwsFormatException,
      );
      expect(await books.listPublications(), isEmpty);
      expect(await Directory('${root.path}/managed').list().length, 0);
    },
  );

  test(
    'transaction failure rolls back all book and track rows and staged files',
    () async {
      await books.listPublications();
      await db.customStatement(
        "CREATE TRIGGER reject_audio BEFORE INSERT ON stored_audio_tracks BEGIN SELECT RAISE(ABORT, 'test failure'); END",
      );
      await expectLater(
        importer.import([
          await candidate('01'),
          await candidate('02'),
        ], title: 'Book'),
        throwsA(anything),
      );
      expect(await books.listPublications(), isEmpty);
      expect(await Directory('${root.path}/managed').list().length, 0);
    },
  );

  test(
    'reordering keeps locator and clocks and rejects a stale or repeated list',
    () async {
      final book = await importer.import([
        await candidate('01'),
        await candidate('02'),
      ], title: 'Book');
      final before = await tracks.list(book.id);
      await progress(before.first);
      await organizer.reorder(
        book.id,
        before.reversed.map((t) => t.id).toList(),
      );
      final after = await tracks.list(book.id);
      expect(after.map((t) => t.id), before.reversed.map((t) => t.id));
      expect(after.last.position, const Duration(seconds: 17));
      expect(
        (await DriftReadingProgressRepository(db).load(book.id))!.locator,
        isA<AudioLocator>().having((l) => l.trackId, 'track', before.first.id),
      );
      await expectLater(
        organizer.reorder(book.id, [before.first.id]),
        throwsA(isA<AudioOrganizationConflict>()),
      );
      await expectLater(
        organizer.reorder(book.id, [before.first.id, before.first.id]),
        throwsA(isA<AudioOrganizationConflict>()),
      );
      expect(
        (await tracks.list(book.id)).map((t) => t.id),
        after.map((t) => t.id),
      );
    },
  );

  test('moving the primary track promotes a remaining track without changing its identity', () async {
    final source = await importer.import([
      await candidate('s1'),
      await candidate('s2'),
    ], title: 'Source');
    final target = await importer.import([
      await candidate('t1'),
    ], title: 'Target');
    final before = await tracks.list(source.id);
    await progress(before.first);
    await organizer.move(
      sourceId: source.id,
      targetId: target.id,
      trackIds: [before.first.id],
    );
    final remaining = (await tracks.list(source.id)).single;
    expect(remaining.id, before.last.id);
    expect(remaining.isPrimary, isTrue);
    expect((await preparation.prepare(source.id)).id, remaining.id);
    expect((await tracks.find(before.first.id))!.publicationId, target.id);
    expect(
      (await tracks.find(before.first.id))!.position,
      const Duration(seconds: 17),
    );
    expect((await books.findById(source.id))!.title, 'Source');
    expect((await books.findById(target.id))!.title, 'Target');
    for (final track in [
      ...await tracks.list(source.id),
      ...await tracks.list(target.id),
    ]) {
      expect(await File.fromUri(track.location!).exists(), isTrue);
    }
  });

  test('merging the final tracks retains assets, history and collection memberships', () async {
    final source = await importer.import([
      await candidate('s1'),
    ], title: 'Source');
    final target = await importer.import([
      await candidate('t1'),
    ], title: 'Target');
    final moved = (await tracks.list(source.id)).single;
    await progress(moved);
    final now = DateTime.now();
    await db
        .into(db.storedBookCollections)
        .insert(
          StoredBookCollectionsCompanion.insert(
            id: 'collection',
            name: 'Books',
            kind: 'manual',
            createdAt: now,
            updatedAt: now,
          ),
        );
    for (final id in [source.id, target.id]) {
      await db
          .into(db.storedCollectionPublications)
          .insert(
            StoredCollectionPublicationsCompanion.insert(
              collectionId: 'collection',
              publicationId: id,
              createdAt: now,
            ),
          );
    }
    await db
        .into(db.storedReadingSessions)
        .insert(
          StoredReadingSessionsCompanion.insert(
            id: 'session',
            publicationId: source.id,
            generation: 0,
            startedAt: now,
            updatedAt: now,
            durationMs: 5000,
            pagesRead: 0,
          ),
        );
    await organizer.move(
      sourceId: source.id,
      targetId: target.id,
      trackIds: [moved.id],
    );
    expect(await books.findById(source.id), isNull);
    expect(
      (await tracks.find(moved.id))!.position,
      const Duration(seconds: 17),
    );
    expect(
      (await db.select(db.storedReadingSessions).getSingle()).publicationId,
      target.id,
    );
    expect(
      (await db.select(db.storedCollectionPublications).getSingle())
          .publicationId,
      target.id,
    );
    final assets = (await books.findById(target.id))!.assets;
    expect(
      assets.where((a) => a.kind == PublicationAssetKind.managedFile),
      hasLength(1),
    );
    expect(
      assets.where((a) => a.kind == PublicationAssetKind.managedAudio),
      hasLength(1),
    );
    expect(await Directory('${root.path}/managed').list().length, 2);
  });

  test('deletion while staging cannot resurrect the target and cleans only new files', () async {
    final target = await importer.import([
      await candidate('target'),
    ], title: 'Target');
    beforeCommit = () => books.delete(target.id);
    await expectLater(
      importer.import([await candidate('later')], targetId: target.id),
      throwsStateError,
    );
    expect(await books.findById(target.id), isNull);
    expect(await Directory('${root.path}/managed').list().length, 1);
  });

  test(
    'failed move rolls back asset ownership and allows a later explicit retry',
    () async {
      final source = await importer.import([
        await candidate('s1'),
      ], title: 'Source');
      final target = await importer.import([
        await candidate('t1'),
      ], title: 'Target');
      final selected = (await tracks.list(source.id)).single;
      await db.customStatement(
        "CREATE TRIGGER reject_move BEFORE UPDATE OF publication_id ON stored_audio_tracks BEGIN SELECT RAISE(ABORT, 'test failure'); END",
      );
      await expectLater(
        organizer.move(
          sourceId: source.id,
          targetId: target.id,
          trackIds: [selected.id],
        ),
        throwsA(anything),
      );
      expect((await tracks.find(selected.id))!.publicationId, source.id);
      expect((await tracks.find(selected.id))!.isPrimary, isTrue);
      expect(await books.listPublications(), hasLength(2));
      await db.customStatement('DROP TRIGGER reject_move');
      await organizer.move(
        sourceId: source.id,
        targetId: target.id,
        trackIds: [selected.id],
      );
      expect((await tracks.find(selected.id))!.publicationId, target.id);
    },
  );

  test(
    'merge preserves the destination cover and owns both original cover assets',
    () async {
      final source = await importer.import([
        await candidate('s1'),
      ], title: 'Source');
      final target = await importer.import([
        await candidate('t1'),
      ], title: 'Target');
      for (final id in [source.id, target.id]) {
        await db
            .into(db.storedPublicationAssets)
            .insert(
              StoredPublicationAssetsCompanion.insert(
                id: '$id-cover',
                publicationId: id,
                kind: PublicationAssetKind.coverImage.name,
                location: Uri.file('/tmp/$id-cover.jpg').toString(),
                createdAt: DateTime.now(),
              ),
            );
      }
      await organizer.move(
        sourceId: source.id,
        targetId: target.id,
        trackIds: (await tracks.list(source.id)).map((t) => t.id).toList(),
      );
      final merged = (await books.findById(target.id))!;
      expect(merged.coverUri, Uri.file('/tmp/${target.id}-cover.jpg'));
      expect(
        merged.assets.where((a) => a.kind == PublicationAssetKind.coverImage),
        hasLength(2),
      );
    },
  );

  test('duplicate content and a deleted target reject the move without losing either clock', () async {
    final file = await candidate('same');
    final source = await importer.import([file], title: 'Version A');
    final target = await importer.import([file], title: 'Version B');
    final selected = (await tracks.list(source.id)).single;
    await progress(selected);
    await expectLater(
      organizer.move(
        sourceId: source.id,
        targetId: target.id,
        trackIds: [selected.id],
      ),
      throwsA(isA<AudioOrganizationConflict>()),
    );
    expect((await tracks.find(selected.id))!.publicationId, source.id);
    expect(
      (await tracks.find(selected.id))!.position,
      const Duration(seconds: 17),
    );
    await books.delete(target.id);
    await expectLater(
      organizer.move(
        sourceId: source.id,
        targetId: target.id,
        trackIds: [selected.id],
      ),
      throwsA(isA<AudioOrganizationConflict>()),
    );
    expect(await File.fromUri(selected.location!).exists(), isTrue);
  });
}
