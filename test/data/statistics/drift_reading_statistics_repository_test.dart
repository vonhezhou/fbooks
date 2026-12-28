import '../../support/drop_publication_version_tables.dart';

import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/application/statistics/reading_statistics_writer.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/statistics/drift_reading_statistics_repository.dart';
import 'package:fbooks/domain/statistics/reading_statistics.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> seed(LocalDatabase db) async {
  await db.customStatement(
    "INSERT INTO stored_library_sources (id,kind,name,endpoint,created_at) VALUES ('local','local','Local',NULL,0)",
  );
  await db.customStatement(
    "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('book','local','Book','text',0,0)",
  );
}

ReadingSessionRecord record({int duration = 5000, int generation = 0}) =>
    ReadingSessionRecord(
      id: 'session',
      publicationId: 'book',
      generation: generation,
      startedAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026, 1, 1, 0, 0, 10),
      durationMs: duration,
      pagesRead: 1,
      pageIndex: 0,
      pageCount: 10,
    );
void _repositoryTests() {
  late LocalDatabase db;
  late DriftReadingStatisticsRepository repository;
  setUp(() async {
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    await seed(db);
    repository = DriftReadingStatisticsRepository(db);
  });
  tearDown(() => db.close());
  test(
    'cumulative retries are idempotent and stale snapshots cannot lower totals',
    () async {
      await repository.save(record());
      await repository.save(record());
      await repository.save(record(duration: 10000));
      await repository.save(record());
      final records = await repository.watchSessions().first;
      expect(records, hasLength(1));
      expect(records.single.durationMs, 10000);
      expect(records.single.pagesRead, 1);
    },
  );
  test(
    'clear advances the generation and rejects delayed old writes',
    () async {
      await repository.save(record());
      await repository.clear();
      expect(await repository.generation(), 1);
      expect(await repository.save(record(duration: 10000)), false);
      expect(await repository.watchSessions().first, isEmpty);
      await repository.save(record(generation: 1));
      expect(await repository.watchSessions().first, hasLength(1));
    },
  );
  test(
    'writer retains failed snapshots after a page closes and can recover',
    () async {
      final writer = ReadingStatisticsWriter(repository);
      addTearDown(writer.close);
      await db.customStatement('PRAGMA query_only = ON');
      await writer.submit(record());
      expect(writer.hasFailures, true);
      await writer.submit(record(duration: 12000));
      await db.customStatement('PRAGMA query_only = OFF');
      await writer.flush();
      expect(writer.hasFailures, false);
      expect((await repository.watchSessions().first).single.durationMs, 12000);
    },
  );
  test('a failed write followed by clear cannot resurrect history', () async {
    final writer = ReadingStatisticsWriter(repository);
    addTearDown(writer.close);
    await db.customStatement('PRAGMA query_only = ON');
    await writer.submit(record());
    await db.customStatement('PRAGMA query_only = OFF');
    await repository.clear();
    await writer.flush();
    expect(writer.hasFailures, false);
    expect(await repository.watchSessions().first, isEmpty);
  });
  test('failed clear rolls back both the history and generation', () async {
    await repository.save(record());
    await db.customStatement('PRAGMA query_only=ON');
    await expectLater(repository.clear(), throwsA(isA<Exception>()));
    expect(await repository.generation(), 0);
    expect(await repository.watchSessions().first, hasLength(1));
    await db.customStatement('PRAGMA query_only=OFF');
    await repository.clear();
    expect(await repository.generation(), 1);
    expect(await repository.watchSessions().first, isEmpty);
  });
  test(
    'publication removal clears statistics in the same transaction',
    () async {
      await repository.save(record());
      await DriftPublicationRepository(db).delete('book');
      expect(await repository.watchSessions().first, isEmpty);
      expect(await repository.save(record()), false);
    },
  );
}

void main() {
  group('repository', _repositoryTests);
  test('schema 10 upgrade retains the library and adds statistics without clearing data', () async {
    final dir = await Directory.systemTemp.createTemp(
      'fbooks-stats-migration-',
    );
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/library.sqlite');
    final old = LocalDatabase.forTesting(NativeDatabase(file));
    await seed(old);
    await old.customStatement('DROP TABLE stored_reading_sessions');
    await old.customStatement('DROP TABLE stored_reading_statistics_states');
    await old.customStatement('DROP TABLE IF EXISTS stored_audio_tracks');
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
    await old.customStatement('PRAGMA user_version=10');
    await old.close();
    final migrated = LocalDatabase.forTesting(NativeDatabase(file));
    addTearDown(migrated.close);
    expect(
      await migrated.select(migrated.storedPublications).get(),
      hasLength(1),
    );
    expect(
      await DriftReadingStatisticsRepository(migrated).watchSessions().first,
      isEmpty,
    );
    await DriftReadingStatisticsRepository(migrated).save(record());
    expect(
      (await migrated.customSelect('PRAGMA user_version').getSingle())
          .data['user_version'],
      18,
    );
  });
}
