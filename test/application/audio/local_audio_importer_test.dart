import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/audio/local_audio_importer.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../data/audio/drift_audio_track_repository_test.dart' show book;

class _Files implements ManagedAssetStore {
  _Files(this.root);
  final Directory root;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final file = File('${root.path}/$assetId.mp3');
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
  @override
  Future<bool> supportsSeeking(Uri file) async => true;

  @override
  Future<Duration> inspect(Uri file) async {
    if ((await File.fromUri(file).readAsBytes()).first == 0) {
      throw StateError('Invalid audio');
    }
    return const Duration(seconds: 30);
  }

  @override
  Future<String> revision(Uri file) async =>
      (await sha256.bind(File.fromUri(file).openRead()).first).toString();
}

void main() {
  late Directory directory, managed;
  late LocalDatabase database;
  late DriftAudioTrackRepository tracks;
  late LocalAudioImporter importer;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fbooks-audio-import-');
    managed = await Directory('${directory.path}/managed').create();
    database = LocalDatabase.forTesting(NativeDatabase.memory());
    await DriftPublicationRepository(database).save(book);
    tracks = DriftAudioTrackRepository(database);
    importer = LocalAudioImporter(
      tracks: tracks,
      files: _Files(managed),
      inspector: _Inspector(),
    );
  });
  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });
  Future<AudioImportCandidate> source(String name, List<int> bytes) async =>
      AudioImportCandidate(
        (await File('${directory.path}/$name').writeAsBytes(bytes)).uri,
        name,
      );

  test(
    'validated batches are managed and duplicate content keeps one track',
    () async {
      final one = await source('one.mp3', [1, 2, 3]);
      await importer.import(book.id, [one]);
      await importer.import(book.id, [
        await source('renamed.mp3', [1, 2, 3]),
      ]);
      expect(await tracks.list(book.id), hasLength(1));
      expect(await managed.list().length, 1);
      await File.fromUri(one.location).delete();
      expect(
        await File.fromUri((await tracks.list(book.id)).single.location!)
            .exists(),
        true,
      );
    },
  );

  test('bad decoding and database failures clean every staged file', () async {
    await expectLater(
      importer.import(book.id, [
        await source('good.mp3', [1]),
        await source('bad.mp3', [0]),
      ]),
      throwsStateError,
    );
    expect(await tracks.list(book.id), isEmpty);
    expect(await managed.list().length, 0);
    await database.customStatement('PRAGMA query_only=ON');
    await expectLater(
      importer.import(book.id, [
        await source('one.mp3', [1]),
      ]),
      throwsA(anything),
    );
    await database.customStatement('PRAGMA query_only=OFF');
    expect(await tracks.list(book.id), isEmpty);
    expect(await managed.list().length, 0);
  });

  test(
    'reimport repairs missing and modified resources while retaining the clock',
    () async {
      final one = await source('one.mp3', [1, 2, 3]);
      final original = (await importer.import(book.id, [one])).single;
      await tracks.saveProgress(
        original.id,
        revision: original.revision,
        position: const Duration(seconds: 8),
        duration: original.duration,
        rate: 1.25,
      );
      await File.fromUri(original.location!).delete();
      final repaired = (await importer.import(book.id, [one])).single;
      expect(repaired.id, original.id);
      expect(repaired.position, const Duration(seconds: 8));
      await File.fromUri(repaired.location!).writeAsBytes([9]);
      final corrected = (await importer.import(book.id, [one])).single;
      expect(corrected.id, original.id);
      expect(corrected.position, const Duration(seconds: 8));
      expect(await managed.list().length, 1);
      expect(
        await _Inspector().revision(corrected.location!),
        original.revision,
      );
    },
  );
}
