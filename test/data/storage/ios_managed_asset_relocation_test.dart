import 'dart:io';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';
import 'package:fbooks/data/storage/publication_version_files.dart';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/storage/ios_managed_asset_relocation.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences/shared_preferences.dart';

const _restoreId = '12345678-1234-1234-1234-123456789012';

void main() {
  late Directory temporary;
  late Directory oldRoot;
  late Directory newRoot;
  late LocalDatabase database;
  late File databaseFile;

  Future<File> file(String relative) async {
    final result = File(path.join(oldRoot.path, relative));
    await result.parent.create(recursive: true);
    return result.writeAsString(relative);
  }

  Future<void> seed(List<PublicationAsset> assets, {Uri? cover}) async {
    await DriftPublicationRepository(database).save(
      Publication(
        id: 'book',
        source: const LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        title: 'Preserved book',
        format: PublicationFormat.epub,
        assets: assets,
        coverUri: cover,
      ),
    );
    for (final audio in assets.where(
      (a) => a.kind == PublicationAssetKind.managedAudio,
    )) {
      await database
          .into(database.storedPublicationAssets)
          .insert(
            StoredPublicationAssetsCompanion.insert(
              id: audio.id,
              publicationId: audio.publicationId,
              kind: audio.kind.name,
              location: audio.location.toString(),
              createdAt: DateTime.utc(2026, 11, 18),
            ),
          );
    }
  }

  PublicationAsset asset(String id, PublicationAssetKind kind, Uri uri) =>
      PublicationAsset(
        id: id,
        publicationId: 'book',
        kind: kind,
        location: uri,
      );

  Future<void> move() async {
    await newRoot.parent.create(recursive: true);
    await oldRoot.rename(newRoot.path);
  }

  Future<void> reopen() async {
    await database.close();
    database = LocalDatabase.forTesting(
      NativeDatabase(databaseFile),
      relocationRoot: () async => newRoot,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    temporary = await Directory.systemTemp.createTemp('fbooks-ios-relocation-');
    oldRoot = Directory(
      path.join(
        temporary.path,
        'Containers',
        'Data',
        'Application',
        '11111111-1111-1111-1111-111111111111',
        'Library',
        'Application Support',
        'fbooks',
      ),
    );
    newRoot = Directory(
      path.join(
        temporary.path,
        'Containers',
        'Data',
        'Application',
        '22222222-2222-2222-2222-222222222222',
        'Library',
        'Application Support',
        'fbooks',
      ),
    );
    databaseFile = File(path.join(temporary.path, 'library.sqlite'));
    database = LocalDatabase.forTesting(NativeDatabase(databaseFile));
  });

  tearDown(() async {
    await database.close();
    await temporary.delete(recursive: true);
  });

  test('container relocation preserves version originals and rebases an interrupted staging journal before recovery', () async {
    final original = await file('library/versions/current-version/source.epub');
    final partial = await file(
      'library/versions/staged-input/source.epub.part',
    );
    await seed([
      asset('primary', PublicationAssetKind.managedFile, original.uri),
    ]);
    final digest = sha256.convert(await original.readAsBytes()).toString();
    await database
        .into(database.storedPublicationVersions)
        .insert(
          StoredPublicationVersionsCompanion.insert(
            id: 'current-version',
            publicationId: 'book',
            format: 'epub',
            sourceSha256: digest,
            location: Value(original.uri.toString()),
            fileName: 'Original',
            byteLength: await original.length(),
            createdAt: DateTime.utc(2026),
          ),
        );
    await database
        .into(database.storedPublicationVersionHeads)
        .insert(
          StoredPublicationVersionHeadsCompanion.insert(
            publicationId: 'book',
            versionId: 'current-version',
            generation: 1,
          ),
        );
    final previousTarget = partial.uri.toString().substring(
      0,
      partial.uri.toString().length - '.part'.length,
    );
    await database
        .into(database.storedPublicationVersionOperations)
        .insert(
          StoredPublicationVersionOperationsCompanion.insert(
            id: 'interrupted',
            publicationId: 'book',
            kind: 'publish',
            state: 'prepared',
            payloadJson: jsonEncode({
              'versionId': 'staged-input',
              'location': previousTarget,
            }),
            createdAt: DateTime.utc(2026),
          ),
        );
    await database.customStatement(
      'INSERT INTO stored_reading_annotations (id,publication_id,locator_type,locator_value,quote,color,note,created_at,updated_at,anchor_proof) VALUES (?,?,?,?,?,?,?,?,?,?)',
      [
        'preserved',
        'book',
        'opaque-future-locator',
        ' {"unknown":true} ',
        'original quote',
        'blue',
        'note',
        0,
        0,
        ' {"version":99} ',
      ],
    );
    final before =
        (await database.select(database.storedReadingAnnotations).getSingle())
            .toJson();
    await move();
    await reopen();
    final stored = await database
        .select(database.storedPublicationVersions)
        .getSingle();
    final expected = Uri.file(
      path.join(newRoot.path, 'library/versions/current-version/source.epub'),
    );
    expect(stored.location, expected.toString());
    expect(stored.sourceSha256, digest);
    final operation = await database
        .select(database.storedPublicationVersionOperations)
        .getSingle();
    expect(
      (jsonDecode(operation.payloadJson) as Map)['location'],
      Uri.file(
        path.join(newRoot.path, 'library/versions/staged-input/source.epub'),
      ).toString(),
    );
    final repository = DriftPublicationVersionRepository(database);
    final files = LocalPublicationVersionFiles(
      root: () async => Directory(path.join(newRoot.path, 'library/versions')),
    );
    final service = PublicationVersions(
      repository: repository,
      publications: DriftPublicationRepository(database),
      files: files,
      sessions: PublicationVersionSessions(),
    );
    await service.recover();
    expect(
      await File(
        path.join(
          newRoot.path,
          'library/versions/staged-input/source.epub.part',
        ),
      ).exists(),
      isFalse,
    );
    expect(await files.verify((await repository.list('book')).single), isTrue);
    expect(
      (await database.select(database.storedReadingAnnotations).getSingle())
          .toJson(),
      before,
    );
  });

  test('database startup rebases owned assets and covers, preserving clocks and source hints', () async {
    final book = await file('library/book.epub');
    final audio = await file('library/audio.m4a');
    final cover = await file('library/cover.png');
    await seed([
      asset('primary', PublicationAssetKind.managedFile, book.uri),
      asset('audio', PublicationAssetKind.managedAudio, audio.uri),
      asset('cover', PublicationAssetKind.coverImage, cover.uri),
      asset('source', PublicationAssetKind.importedSource, book.uri),
    ], cover: cover.uri);
    final now = DateTime.utc(2026, 11, 18);
    await database
        .into(database.storedAudioTracks)
        .insert(
          StoredAudioTracksCompanion.insert(
            id: 'track',
            assetId: const Value('audio'),
            publicationId: 'book',
            title: 'Narration',
            sourceLocation: Value(audio.uri.toString()),
            revision: 'stable-audio-revision',
            sortIndex: 0,
            durationMs: 30000,
            positionMs: const Value(9000),
            rate: const Value(1.5),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await database
        .into(database.storedBookCollections)
        .insert(
          StoredBookCollectionsCompanion.insert(
            id: 'shelf',
            name: 'Shelf',
            kind: 'custom',
            coverUri: Value(cover.uri.toString()),
            createdAt: now,
            updatedAt: now,
          ),
        );
    const locator = TextOffsetLocator(
      chapterIndex: 2,
      offset: 0,
      paragraphIndex: 4,
      characterOffset: 17,
    );
    await DriftReadingProgressRepository(database).save(
      ReadingProgress(publicationId: 'book', locator: locator, updatedAt: now),
    );
    await DriftReadingAnnotationRepository(database).save(
      ReadingAnnotation(
        id: 'note',
        publicationId: 'book',
        locator: TextOffsetLocator(
          chapterIndex: 2,
          offset: 0,
          textRange: TextRange(
            chapterKey: 'chapter:2',
            revision: 'revision',
            start: 10,
            end: 16,
          ),
        ),
        quote: 'Stable',
        color: AnnotationColor.blue,
        note: 'Keep this note',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final annotationBefore =
        (await database.select(database.storedReadingAnnotations).get()).single;
    final audioBefore =
        (await database.select(database.storedAudioTracks).get()).single;
    final progressBefore =
        (await database.select(database.storedReadingProgresses).get()).single;
    final metadataBefore =
        (await database.select(database.storedPublications).get()).single;
    await move();
    await reopen();
    final stored = (await DriftPublicationRepository(database)
        .findById('book'))!;
    final byId = {for (final a in stored.assets) a.id: a.location};
    expect(
      byId['primary'],
      File(path.join(newRoot.path, 'library/book.epub')).uri,
    );
    expect(
      byId['audio'],
      File(path.join(newRoot.path, 'library/audio.m4a')).uri,
    );
    expect(
      byId['cover'],
      File(path.join(newRoot.path, 'library/cover.png')).uri,
    );
    expect(byId['source'], book.uri);
    expect(stored.coverUri, byId['cover']);
    final shelf =
        (await database.select(database.storedBookCollections).get()).single;
    expect(shelf.coverUri, byId['cover'].toString());
    expect(
      (await database.select(database.storedAudioTracks).get()).single,
      audioBefore,
    );
    expect(
      (await database.select(database.storedReadingProgresses).get()).single,
      progressBefore,
    );
    expect(
      (await database.select(database.storedReadingAnnotations).get()).single,
      annotationBefore,
    );
    expect(
      (await database.select(database.storedPublications).get())
          .single
          .updatedAt,
      metadataBefore.updatedAt,
    );
    final track = (await DriftAudioTrackRepository(database).list('book'))
        .single;
    expect(track.location, byId['audio']);
    expect(track.position, const Duration(seconds: 9));
    expect(track.rate, 1.5);
    expect(track.sourceLocation, audio.uri);
    await reopen();
    expect(
      (await DriftPublicationRepository(database).findById('book'))!.coverUri,
      byId['cover'],
    );
  });

  test(
    'keeps existing, missing, external and symlink paths unchanged',
    () async {
      final kept = await file('library/kept.epub');
      final missing = await file('library/missing.epub');
      final linked = await file('library/linked.epub');
      final outside = File(path.join(temporary.path, 'external.epub'));
      await outside.writeAsString('External');
      await newRoot.create(recursive: true);
      final newLibrary = await Directory(path.join(newRoot.path, 'library'))
          .create();
      await File(path.join(newLibrary.path, 'kept.epub'))
          .writeAsString('different');
      await Link(path.join(newLibrary.path, 'linked.epub'))
          .create(outside.path);
      await linked.delete();
      await missing.delete();
      await seed([
        asset('kept', PublicationAssetKind.managedFile, kept.uri),
        asset('missing', PublicationAssetKind.managedFile, missing.uri),
        asset('linked', PublicationAssetKind.managedFile, linked.uri),
        asset('external', PublicationAssetKind.localFile, outside.uri),
        asset(
          'remote',
          PublicationAssetKind.remoteContent,
          Uri.parse('https://example.com/book'),
        ),
      ]);
      final before = await database
          .select(database.storedPublicationAssets)
          .get();
      await relocateIosManagedAssets(database, newRoot);
      expect(
        await database.select(database.storedPublicationAssets).get(),
        before,
      );
      expect(await kept.readAsString(), 'library/kept.epub');
      expect(await outside.readAsString(), 'External');
    },
  );

  test('rejects other application folders and ancestors that link outside the root', () async {
    final original = await file('library/escaped/book.epub');
    final font = await file('fonts/font.bin');
    final outside = await Directory(path.join(temporary.path, 'outside'))
        .create();
    await File(path.join(outside.path, 'book.epub')).writeAsString('outside');
    await newRoot.create(recursive: true);
    await Directory(path.join(newRoot.path, 'library')).create();
    await Link(path.join(newRoot.path, 'library/escaped')).create(outside.path);
    await Directory(path.join(newRoot.path, 'fonts')).create();
    await File(path.join(newRoot.path, 'fonts/font.bin')).writeAsString('font');
    await seed([
      asset('escape', PublicationAssetKind.managedFile, original.uri),
      asset('font', PublicationAssetKind.managedFile, font.uri),
    ]);
    await original.delete();
    await font.delete();
    final before = await database
        .select(database.storedPublicationAssets)
        .get();
    await relocateIosManagedAssets(database, newRoot);
    expect(
      await database.select(database.storedPublicationAssets).get(),
      before,
    );
  });

  test(
    'a failed cover update rolls back every reference and can be retried',
    () async {
      final book = await file('library/book.epub');
      final cover = await file('library/cover.png');
      await seed([
        asset('primary', PublicationAssetKind.managedFile, book.uri),
      ], cover: cover.uri);
      await database.customStatement(
        "CREATE TRIGGER fail_cover BEFORE UPDATE ON stored_publications BEGIN SELECT RAISE(ABORT, 'injected failure'); END",
      );
      await move();
      await expectLater(
        relocateIosManagedAssets(database, newRoot),
        throwsA(isA<SqliteException>()),
      );
      expect(
        (await DriftPublicationRepository(database).findById('book'))!
            .assets
            .single
            .location,
        book.uri,
      );
      await database.customStatement('DROP TRIGGER fail_cover');
      await relocateIosManagedAssets(database, newRoot);
      final result = (await DriftPublicationRepository(database)
          .findById('book'))!;
      expect(
        result.assets.single.location,
        File(path.join(newRoot.path, 'library/book.epub')).uri,
      );
      expect(
        result.coverUri,
        File(path.join(newRoot.path, 'library/cover.png')).uri,
      );
    },
  );

  test(
    'backup recovery retains restored files after automatic location rebasing',
    () async {
      final book = await file(
        'backup-restores/$_restoreId/library/owned/book.epub',
      );
      await seed([asset('restored', PublicationAssetKind.localFile, book.uri)]);
      await move();
      await reopen();
      await LocalLibraryBackup(database, root: () async => newRoot).recover();
      final stored = (await DriftPublicationRepository(database)
          .findById('book'))!;
      final target = File.fromUri(stored.assets.single.location);
      expect(
        await target.readAsString(),
        'backup-restores/$_restoreId/library/owned/book.epub',
      );
      expect(path.isWithin(newRoot.path, target.path), isTrue);
    },
  );
}
