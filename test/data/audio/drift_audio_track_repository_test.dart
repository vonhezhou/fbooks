import '../../support/drop_publication_version_tables.dart';

import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';

const book = Publication(
  id: 'book',
  source: LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Local',
  ),
  title: 'Book',
  format: PublicationFormat.text,
);
AudioTrack track(String id, {String? revision, Uri? location}) => AudioTrack(
  id: id,
  publicationId: book.id,
  title: id,
  location: location ?? Uri.file('/tmp/$id.mp3'),
  revision: revision ?? List.filled(64, id == 'second' ? 'b' : 'a').join(),
  duration: const Duration(seconds: 30),
);

void _repositoryTests() {
  late LocalDatabase database;
  late DriftAudioTrackRepository repository;
  setUp(() async {
    database = LocalDatabase.forTesting(NativeDatabase.memory());
    repository = DriftAudioTrackRepository(database);
    await DriftPublicationRepository(database).save(book);
  });
  tearDown(() => database.close());

  test('track order, content deduplication and independent progress survive book edits', () async {
    await repository.add([track('first'), track('second')]);
    final duplicate = await repository.add([track('copy')]);
    expect(duplicate.single.id, 'first');
    await repository.saveProgress(
      'first',
      revision: track('first').revision,
      position: const Duration(seconds: 9),
      duration: const Duration(seconds: 30),
      rate: 1.5,
    );
    await DriftPublicationRepository(database).save(book);
    final stored = await repository.list(book.id);
    expect(stored.map((track) => track.id), ['first', 'second']);
    expect(stored.first.position, const Duration(seconds: 9));
    expect(stored.first.location, track('first').location);
    expect(stored.first.rate, 1.5);
    await expectLater(
      repository.saveProgress(
        'first',
        revision: 'changed',
        position: Duration.zero,
        duration: const Duration(seconds: 30),
        rate: 1,
      ),
      throwsStateError,
    );
    expect(await repository.delete('other', 'first'), isNull);
    await DriftPublicationRepository(database).delete(book.id);
    expect(await repository.list(book.id), isEmpty);
  });

  test(
    'stale publication snapshots cannot resurrect a removed audio asset',
    () async {
      final books = DriftPublicationRepository(database);
      await repository.add([track('first')]);
      final snapshot = (await books.findById(book.id))!;
      await repository.delete(book.id, 'first');
      await books.save(snapshot);
      expect(await repository.list(book.id), isEmpty);
      expect(
        await database.select(database.storedPublicationAssets).get(),
        isEmpty,
      );
    },
  );

  test('failed batch import rolls back assets and track metadata', () async {
    final invalid = AudioTrack(
      id: 'bad',
      publicationId: book.id,
      title: 'Bad',
      location: Uri.file('/tmp/bad'),
      revision: 'invalid',
      duration: const Duration(seconds: 1),
    );
    await expectLater(
      repository.add([track('first'), invalid]),
      throwsArgumentError,
    );
    expect(await repository.list(book.id), isEmpty);
    expect(
      await database.select(database.storedPublicationAssets).get(),
      isEmpty,
    );
  });

  test('same-content repair replaces only the expected missing location and preserves progress', () async {
    await repository.add([track('first')]);
    await repository.saveProgress(
      'first',
      revision: track('first').revision,
      position: const Duration(seconds: 12),
      duration: const Duration(seconds: 30),
      rate: 1.25,
    );
    final repaired = await repository.add(
      [track('repair')],
      repairLocations: {'first': track('first').location},
    );
    expect(repaired.single.id, 'first');
    expect(repaired.single.location, track('repair').location);
    expect(repaired.single.position, const Duration(seconds: 12));
    final concurrent = await repository.add(
      [track('later')],
      repairLocations: {'first': track('first').location},
    );
    expect(concurrent.single.location, track('repair').location);
  });
}

void main() {
  group('repository', _repositoryTests);
  test('schema 12 migration separates asset references without losing paired clocks', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-audio-schema12-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/library.sqlite');
    final old = LocalDatabase.forTesting(NativeDatabase(file));
    await DriftPublicationRepository(old).save(book);
    final legacy = DriftAudioTrackRepository(old);
    await legacy.add([track('legacy')]);
    await legacy.saveProgress(
      'legacy',
      revision: track('legacy').revision,
      position: const Duration(seconds: 9),
      duration: const Duration(seconds: 30),
      rate: 1.5,
    );
    await old.customStatement(
      'ALTER TABLE stored_audio_tracks DROP COLUMN asset_id',
    );
    await old.customStatement(
      'ALTER TABLE stored_publications DROP COLUMN metadata_json',
    );
    await old.customStatement(
      'ALTER TABLE stored_publications DROP COLUMN user_metadata_json',
    );
    await old.customStatement(
      'ALTER TABLE stored_reading_annotations DROP COLUMN anchor_proof',
    );
    await dropPublicationVersionTables(old);
    await old.customStatement(
      'ALTER TABLE stored_library_sources DROP COLUMN plugin_manifest',
    );
    await old.customStatement('PRAGMA user_version=12');
    await old.close();
    final migrated = LocalDatabase.forTesting(NativeDatabase(file));
    addTearDown(migrated.close);
    final restored = (await DriftAudioTrackRepository(migrated)
        .find('legacy'))!;
    expect(restored.assetId, 'legacy');
    expect(restored.position, const Duration(seconds: 9));
    expect(restored.rate, 1.5);
    expect(restored.location, track('legacy').location);
  });

  test(
    'schema 11 migration retains existing publications and progress',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'fbooks-audio-migration-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/library.sqlite');
      final old = LocalDatabase.forTesting(NativeDatabase(file));
      await DriftPublicationRepository(old).save(book);
      await old.customStatement('DROP TABLE stored_audio_tracks');
      await old.customStatement(
        'ALTER TABLE stored_publications DROP COLUMN metadata_json',
      );
      await old.customStatement(
        'ALTER TABLE stored_publications DROP COLUMN user_metadata_json',
      );
      await old.customStatement(
        'ALTER TABLE stored_reading_annotations DROP COLUMN anchor_proof',
      );
      await dropPublicationVersionTables(old);
      await old.customStatement(
        'ALTER TABLE stored_library_sources DROP COLUMN plugin_manifest',
      );
      await old.customStatement('PRAGMA user_version=11');
      await old.close();
      final migrated = LocalDatabase.forTesting(NativeDatabase(file));
      addTearDown(migrated.close);
      expect(
        (await DriftPublicationRepository(migrated).findById(book.id))!.title,
        book.title,
      );
      expect(await DriftAudioTrackRepository(migrated).list(book.id), isEmpty);
      await DriftAudioTrackRepository(migrated).add([track('first')]);
      expect(
        (await migrated.customSelect('PRAGMA user_version').getSingle())
            .data['user_version'],
        18,
      );
    },
  );
}
