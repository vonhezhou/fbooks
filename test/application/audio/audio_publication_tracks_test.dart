import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/audio/audio_publication_tracks.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/data/audio/audio_publication_inspector.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

class _Files implements ManagedAssetStore {
  const _Files(this.root);
  final Directory root;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final file = File('${root.path}/$assetId.${fileName.split('.').last}');
    final sink = file.openWrite();
    await sink.addStream(bytes);
    await sink.close();
    return file.uri;
  }

  @override
  Future<void> delete(Uri location) async {
    final file = File.fromUri(location);
    if (await file.exists()) await file.delete();
  }
}

class _Inspector implements AudioFileInspector {
  bool seekable = true;
  @override
  Future<bool> supportsSeeking(Uri file) async => seekable;

  @override
  Future<Duration> inspect(Uri file) async {
    final bytes = await File.fromUri(file).readAsBytes();
    if (bytes.isEmpty || bytes.first == 0) {
      throw const FormatException('Invalid audio');
    }
    return const Duration(seconds: 60);
  }

  @override
  Future<String> revision(Uri file) async =>
      (await sha256.bind(File.fromUri(file).openRead()).first).toString();
}

class _Encodings implements ComicArchiveFileNameEncodingRepository {
  @override
  Future<String?> load(String publicationId) async => null;
  @override
  Future<void> save(String publicationId, String? name) async {}
  @override
  Future<void> delete(String publicationId) async {}
}

void main() {
  late Directory root, managed;
  late LocalDatabase database;
  late DriftPublicationRepository books;
  late DriftAudioTrackRepository tracks;
  late LocalPublicationImporter importer;
  late AudioPublicationTracks prepare;
  late _Files files;
  late _Inspector inspector;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-audio-books-');
    managed = await Directory('${root.path}/managed').create();
    database = LocalDatabase.forTesting(NativeDatabase.memory());
    books = DriftPublicationRepository(database);
    tracks = DriftAudioTrackRepository(database);
    files = _Files(managed);
    inspector = _Inspector();
    importer = LocalPublicationImporter(
      books,
      files,
      publicationFormatInspector: AudioPublicationInspector(inspector),
    );
    prepare = AudioPublicationTracks(
      publications: books,
      tracks: tracks,
      inspector: inspector,
    );
  });
  tearDown(() async {
    await database.close();
    await root.delete(recursive: true);
  });
  Future<LocalPublicationCandidate> source(
    String name,
    List<int> bytes,
  ) async => LocalPublicationCandidate(
    fileName: name,
    location: (await File('${root.path}/$name').writeAsBytes(bytes)).uri,
  );
  test('ordinary audio import prepares one primary track without copying the file again', () async {
    final original = await source('Book.MP3', [1, 2, 3]);
    final result = await importer.importCandidates([original]);
    final book = result.imported.single;
    expect(book.format, PublicationFormat.audio);
    expect(await tracks.list(book.id), isEmpty);
    final primary = await prepare.prepare(book.id);
    expect(
      primary.location,
      book.assets
          .singleWhere(
            (asset) => asset.kind == PublicationAssetKind.managedFile,
          )
          .location,
    );
    expect(primary.isPrimary, true);
    expect(primary.assetId, isNot(primary.id));
    expect(await managed.list().length, 1);
    await File.fromUri(original.location).delete();
    expect(await File.fromUri(primary.location!).exists(), true);
    await tracks.saveProgress(
      primary.id,
      revision: primary.revision,
      position: const Duration(seconds: 12),
      duration: primary.duration,
      rate: 1.5,
    );
    final progress = (await DriftReadingProgressRepository(database)
        .load(book.id))!;
    expect(progress.locator, isA<AudioLocator>());
    expect((progress.locator as AudioLocator).trackId, primary.id);
    expect(progress.progression, .2);
    expect((await tracks.resumeTrack(book.id))!.id, primary.id);
  });
  test('bad decoding and failed primary indexing preserve recoverable library state', () async {
    await expectLater(
      importer.importCandidates([
        await source('bad.m4a', [0]),
      ]),
      throwsFormatException,
    );
    expect(await books.listPublications(), isEmpty);
    expect(await managed.list().length, 0);
    final book = (await importer.importCandidates([
      await source('good.m4b', [1]),
    ])).imported.single;
    await database.customStatement('PRAGMA query_only=ON');
    await expectLater(prepare.prepare(book.id), throwsA(anything));
    await database.customStatement('PRAGMA query_only=OFF');
    expect(
      (await books.findById(book.id))!.assets
          .any((asset) => asset.kind.isReadableLocalFile),
      true,
    );
    expect((await prepare.prepare(book.id)).isPrimary, true);
  });
  test('normal repair changes the primary asset while retaining stable identity and clock', () async {
    final original = await source('book.m4a', [1, 2]);
    final book = (await importer.importCandidates([original])).imported.single;
    final primary = await prepare.prepare(book.id);
    await tracks.saveProgress(
      primary.id,
      revision: primary.revision,
      position: const Duration(seconds: 19),
      duration: primary.duration,
      rate: 1.25,
    );
    await File.fromUri(primary.location!).delete();
    final repairer = LocalPublicationRepairer(
      books,
      files,
      comicArchiveFileNameEncodingRepository: _Encodings(),
      publicationFormatInspector: AudioPublicationInspector(inspector),
    );
    await repairer.repair(publicationId: book.id, replacement: original);
    final repaired = (await tracks.find(primary.id))!;
    expect(repaired.location, isNot(primary.location));
    expect(repaired.assetId, isNot(primary.assetId));
    expect(repaired.position, const Duration(seconds: 19));
    expect(repaired.rate, 1.25);
    expect(await File.fromUri(repaired.location!).exists(), true);
    expect((await prepare.prepare(book.id)).id, primary.id);
    await expectLater(tracks.delete(book.id, primary.id), throwsStateError);
  });
  test(
    'same-revision start-only primary restart retains the audio locator',
    () async {
      inspector.seekable = false;
      final original = await source('book.m4b', [1, 2]);
      final book = (await importer.importCandidates([original]))
          .imported
          .single;
      final primary = await prepare.prepare(book.id);
      await tracks.saveProgress(
        primary.id,
        revision: primary.revision,
        position: const Duration(seconds: 17),
        duration: primary.duration,
        rate: 1.5,
      );
      final before = await DriftReadingProgressRepository(database)
          .load(book.id);
      inspector.seekable = false;
      final restarted = await prepare.prepare(book.id, restart: true);
      expect(restarted.position, const Duration(seconds: 17));
      expect(restarted.rate, 1.5);
      final after = await DriftReadingProgressRepository(database)
          .load(book.id);
      expect(
        ReadingLocatorCodec.encode(after!.locator).value,
        ReadingLocatorCodec.encode(before!.locator).value,
      );
      expect(after.progression, before.progression);
    },
  );

  test(
    'revised audio keeps its old checkpoint until an explicit primary restart',
    () async {
      final original = await source('book.mp3', [1, 2]);
      final book = (await importer.importCandidates([original]))
          .imported
          .single;
      final primary = await prepare.prepare(book.id);
      await tracks.saveProgress(
        primary.id,
        revision: primary.revision,
        position: const Duration(seconds: 17),
        duration: primary.duration,
        rate: 1.5,
      );
      await File.fromUri(primary.location!).writeAsBytes([4, 5]);
      final revised = await prepare.prepare(book.id);
      expect(revised.revision, primary.revision);
      expect(revised.position, const Duration(seconds: 17));
      final restarted = await prepare.prepare(book.id, restart: true);
      expect(restarted.revision, isNot(primary.revision));
      expect(restarted.position, Duration.zero);
      expect(
        (await DriftReadingProgressRepository(database).load(book.id))!
            .progression,
        0,
      );
    },
  );
}
