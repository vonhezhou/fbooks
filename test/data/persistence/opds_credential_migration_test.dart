import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/data/sources/shared_preferences_search_scope_repository.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/sources/search_scope_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/opds_credential_migration.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/opds_fakes.dart';

class _Scope implements SearchScopeRepository {
  Set<String>? ids;
  bool failSave = false;
  @override
  Future<Set<String>?> load() async => ids;
  @override
  Future<void> save(Set<String> sourceIds) async {
    if (failSave) throw StateError('preferences unavailable');
    ids = sourceIds;
  }
}

class _Credentials extends FakeOpdsCredentialsRepository {
  int? failSaveAt;
  int saves = 0;
  bool failDelete = false;
  @override
  Future<void> save(String sourceId, OpdsCredentials credentials) async {
    if (++saves == failSaveAt) throw StateError('keychain unavailable');
    await super.save(sourceId, credentials);
  }

  @override
  Future<void> delete(String sourceId) async {
    if (failDelete) throw StateError('keychain delete unavailable');
    await super.delete(sourceId);
  }
}

const oldRoot = 'https://old.test/api/opds/old-private-key';
const currentRoot = 'https://new.test/api/opds/new-private-key';
const oldId = 'opds:$oldRoot';

Future<void> seed(LocalDatabase db, String file) async {
  await db.customStatement(
    'INSERT INTO stored_library_sources (id,kind,name,endpoint,created_at) VALUES (?,?,?,?,?)',
    [oldId, 'opds', 'My books', currentRoot, 7],
  );
  await db.customStatement(
    'INSERT INTO stored_publications (id,source_id,title,format,cover_uri,created_at,updated_at,user_metadata_json) VALUES (?,?,?,?,?,?,?,?)',
    [
      'book',
      oldId,
      'Book',
      'epub',
      '$currentRoot/cover',
      11,
      12,
      '{"title":"Edited title"}',
    ],
  );
  for (final asset in [
    ['managed', 'managedFile', file],
    ['remote', 'remoteAcquisition', '$oldRoot/book.epub'],
    ['audio', 'managedAudio', file],
  ]) {
    await db.customStatement(
      'INSERT INTO stored_publication_assets VALUES (?,?,?,?,?,?)',
      [asset[0], 'book', asset[1], asset[2], null, 13],
    );
  }
  await db.customStatement(
    'INSERT INTO stored_reading_progresses VALUES (?,?,?,?,?)',
    ['book', 'text-offset', '0:17', 0.4, 21],
  );
  await db.customStatement(
    'INSERT INTO stored_reading_bookmarks VALUES (?,?,?,?,?,?)',
    ['bookmark', 'book', 'Chapter mark', 'text-offset', '0:17', 22],
  );
  await db.customStatement(
    'INSERT INTO stored_reading_annotations (id,publication_id,locator_type,locator_value,quote,color,note,created_at,updated_at) VALUES (?,?,?,?,?,?,?,?,?)',
    [
      'note',
      'book',
      'text-offset',
      '0:17',
      'Quote',
      'yellow',
      'Keep this',
      23,
      24,
    ],
  );
  await db.customStatement(
    'INSERT INTO stored_book_collections VALUES (?,?,?,?,?,?,?)',
    [
      'collection',
      'Books',
      'custom',
      null,
      '$oldRoot/collection-cover',
      25,
      26,
    ],
  );
  await db.customStatement(
    'INSERT INTO stored_collection_publications VALUES (?,?,?)',
    ['collection', 'book', 27],
  );
  await db.customStatement(
    'INSERT INTO stored_reading_sessions VALUES (?,?,?,?,?,?,?,?,?)',
    ['session', 'book', 1, 28, 29, 17000, 2, 1, 8],
  );
  await db.customStatement(
    'INSERT INTO stored_audio_tracks (id,asset_id,publication_id,title,source_location,revision,sort_index,duration_ms,position_ms,rate,created_at,updated_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)',
    [
      'track',
      'audio',
      'book',
      'Track',
      '$oldRoot/book.m4a',
      sha256.convert(utf8.encode('managed-original')).toString(),
      0,
      30000,
      7000,
      1.5,
      30,
      31,
    ],
  );
  await db.customStatement(
    'INSERT INTO stored_backup_restores VALUES (?,?,?)',
    [
      'restore',
      jsonEncode({
        'settings': {
          'search.source-ids': [oldId, 'other'],
        },
        'files': {},
      }),
      32,
    ],
  );
}

Future<Map<String, List<Map<String, dynamic>>>> snapshot(
  LocalDatabase db,
) async {
  final names = await db
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
      )
      .get();
  return {
    for (final name in names)
      name.read<String>('name'):
          (await db
                  .customSelect('SELECT * FROM "${name.read<String>('name')}"')
                  .get())
              .map((row) => row.data)
              .toList(),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LocalDatabase db;
  late _Credentials credentials;
  late _Scope scope;
  Directory? fileRoot;
  setUp(() async {
    fileRoot = null;
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    credentials = _Credentials()
      ..values[oldId] = const OpdsCredentials(
        username: 'reader',
        password: 'basic-password',
      );
    scope = _Scope()..ids = {oldId, 'other'};
    await seed(db, 'file:///managed/book.epub');
  });
  tearDown(() async {
    await db.close();
    if (fileRoot != null) await fileRoot!.delete(recursive: true);
  });
  Future<File> useFile() async {
    await db.close();
    fileRoot = await Directory.systemTemp.createTemp('fbooks-opds-migration-');
    final file = File('${fileRoot!.path}/library.sqlite');
    db = LocalDatabase.forTesting(
      NativeDatabase(
        file,
        setup: (raw) {
          raw.execute('PRAGMA journal_mode = WAL');
          raw.execute('PRAGMA wal_autocheckpoint = 0');
          raw.execute('PRAGMA busy_timeout = 0');
        },
      ),
    );
    final managed = await File('${fileRoot!.path}/book.epub')
        .writeAsString('managed-original');
    await seed(db, managed.uri.toString());
    return file;
  }

  Future<bool> fileContainsCredentials() async {
    for (final entity in fileRoot!.listSync()) {
      if (entity is! File) continue;
      final text = latin1.decode(await entity.readAsBytes());
      if (text.contains('old-private-key') ||
          text.contains('new-private-key')) {
        return true;
      }
    }
    return false;
  }

  Future<void> expectCompletedFromPending(
    Map<String, List<Map<String, dynamic>>> pending,
  ) async {
    final completed = await snapshot(db);
    final beforeSource = Map<String, dynamic>.from(
      pending['stored_library_sources']!.single,
    )..remove('endpoint');
    final afterSource = Map<String, dynamic>.from(
      completed['stored_library_sources']!.single,
    )..remove('endpoint');
    expect(afterSource, beforeSource);
    final id = afterSource['id'] as String;
    expect(
      credentials.values[id]!.url!
          .reveal(
            Uri.parse(
              completed['stored_library_sources']!.single['endpoint'] as String,
            ),
          )
          .toString(),
      currentRoot,
    );
    expect(
      Map.of(completed)..remove('stored_library_sources'),
      Map.of(pending)..remove('stored_library_sources'),
    );
  }

  Future<void> migrate() => migrateLegacyOpdsCredentials(
    db,
    credentials: credentials,
    searchScope: scope,
  );

  test('moves all credential references while preserving books, locations and clocks', () async {
    final before = await snapshot(db);
    await migrate();
    final after = await snapshot(db);
    final source = after['stored_library_sources']!.single;
    final id = source['id'] as String;
    expect(id, startsWith('opds:migrated:'));
    expect(source['created_at'], 7);
    expect(scope.ids, {id, 'other'});
    expect(credentials.values.keys, [id]);
    final saved = credentials.values[id]!;
    expect(saved.username, 'reader');
    expect(saved.password, 'basic-password');
    expect(saved.migrationPreviousIds, [oldId]);
    expect(
      saved.url!.reveal(Uri.parse(source['endpoint'] as String)).toString(),
      currentRoot,
    );
    expect(after.toString(), isNot(contains('private-key')));
    final book = after['stored_publications']!.single;
    final original =
        Map<String, dynamic>.from(before['stored_publications']!.single)
          ..['source_id'] = id
          ..['cover_uri'] = book['cover_uri'];
    expect(book, original);
    for (final table in [
      'stored_reading_progresses',
      'stored_reading_bookmarks',
      'stored_reading_annotations',
      'stored_collection_publications',
      'stored_reading_sessions',
    ]) {
      expect(after[table], before[table], reason: table);
    }
    final track = after['stored_audio_tracks']!.single;
    expect(
      saved.url!
          .reveal(Uri.parse(track['source_location'] as String))
          .toString(),
      '$oldRoot/book.m4a',
    );
    expect(
      Map.of(track)..remove('source_location'),
      Map.of(before['stored_audio_tracks']!.single)..remove('source_location'),
    );
    final assets = after['stored_publication_assets']!;
    expect(
      assets.firstWhere((a) => a['id'] == 'managed'),
      before['stored_publication_assets']!.first,
    );
    final pending = jsonDecode(
      after['stored_backup_restores']!.single['pending_json'] as String,
    ) as Map;
    expect((pending['settings'] as Map)['search.source-ids'], [id, 'other']);
    await migrate();
    expect(await snapshot(db), after);
  });

  test('new secure record failure retains old DB and Basic credentials and resumes target', () async {
    final before = await snapshot(db);
    credentials.failSaveAt = 2;
    await expectLater(
      migrate(),
      throwsA(isA<OpdsCredentialMigrationException>()),
    );
    expect(await snapshot(db), before);
    expect(credentials.values[oldId]!.password, 'basic-password');
    final target = credentials.values[oldId]!.migrationTargetId;
    expect(target, isNotNull);
    credentials.failSaveAt = null;
    await migrate();
    expect(
      (await snapshot(db))['stored_library_sources']!.single['id'],
      target,
    );
  });

  test(
    'SQL failure rolls back all book references and can resume same journal',
    () async {
      await db.customStatement(
        "CREATE TRIGGER reject_migration BEFORE UPDATE ON stored_publications BEGIN SELECT RAISE(ABORT, 'synthetic write failure'); END",
      );
      final before = await snapshot(db);
      await expectLater(
        migrate(),
        throwsA(isA<OpdsCredentialMigrationException>()),
      );
      expect(await snapshot(db), before);
      final target = credentials.values[oldId]!.migrationTargetId;
      await db.customStatement('DROP TRIGGER reject_migration');
      await migrate();
      expect(
        (await snapshot(db))['stored_library_sources']!.single['id'],
        target,
      );
    },
  );

  test(
    'preference failure after commit leaves recoverable secure journal',
    () async {
      scope.failSave = true;
      await expectLater(
        migrate(),
        throwsA(isA<OpdsCredentialMigrationException>()),
      );
      final after = await snapshot(db);
      final id = after['stored_library_sources']!.single['id'] as String;
      expect(id, isNot(oldId));
      expect(scope.ids, contains(oldId));
      expect(credentials.values[id]!.migrationPreviousIds, [oldId]);
      expect(credentials.values[oldId]!.password, 'basic-password');
      scope.failSave = false;
      await migrate();
      expect(scope.ids, {id, 'other'});
      expect(credentials.values.keys, [id]);
      await expectCompletedFromPending(after);
    },
  );

  test(
    'old keychain deletion failure retains cleanup journal until retry',
    () async {
      credentials.failDelete = true;
      await expectLater(
        migrate(),
        throwsA(isA<OpdsCredentialMigrationException>()),
      );
      final after = await snapshot(db);
      final id = after['stored_library_sources']!.single['id'] as String;
      expect(credentials.values[id]!.migrationPreviousIds, [oldId]);
      credentials.failDelete = false;
      await migrate();
      expect(credentials.values.keys, [id]);
      await expectCompletedFromPending(after);
    },
  );
  test(
    'file SQLite and WAL contain no credential bytes after migration',
    () async {
      await useFile();
      expect(await fileContainsCredentials(), isTrue);
      final original = await File('${fileRoot!.path}/book.epub').readAsBytes();
      await migrate();
      expect(await fileContainsCredentials(), isFalse);
      expect(await File('${fileRoot!.path}/book.epub').readAsBytes(), original);
      expect(
        (await db.customSelect('PRAGMA foreign_key_check').get()),
        isEmpty,
      );
    },
  );

  test('real reader lock leaves physical cleanup pending and resumes after release', () async {
    final file = await useFile();
    final reader = LocalDatabase.forTesting(NativeDatabase(file));
    try {
      await reader.customStatement('BEGIN');
      await reader.customSelect('SELECT * FROM stored_library_sources').get();
      await expectLater(
        migrate(),
        throwsA(isA<OpdsCredentialMigrationException>()),
      );
      final safeId =
          (await snapshot(db))['stored_library_sources']!.single['id']
              as String;
      expect(safeId, isNot(oldId));
      expect(credentials.values[safeId]!.migrationPreviousIds, [oldId]);
      expect(await fileContainsCredentials(), isTrue);
      await reader.customStatement('ROLLBACK');
      await migrate();
      expect(await fileContainsCredentials(), isFalse);
      expect(credentials.values[safeId]!.migrationPreviousIds, [oldId]);
    } finally {
      await reader.close();
    }
  });

  test('startup preparation completes before publication or backup queries can observe old ids', () async {
    final file = await useFile();
    await db.close();
    db = LocalDatabase.forTesting(
      NativeDatabase(file),
      prepareSources: (database) => migrateLegacyOpdsCredentials(
        database,
        credentials: credentials,
        searchScope: scope,
      ),
    );
    final book = await db.select(db.storedPublications).getSingle();
    expect(book.sourceId, startsWith('opds:migrated:'));
    expect(await fileContainsCredentials(), isFalse);
  });

  test('failed startup preparation can retry on the same database after secure storage recovers', () async {
    final file = await useFile();
    await db.close();
    db = LocalDatabase.forTesting(
      NativeDatabase(file),
      prepareSources: (database) => migrateLegacyOpdsCredentials(
        database,
        credentials: credentials,
        searchScope: scope,
      ),
    );
    credentials.failSaveAt = 1;
    await expectLater(
      db.select(db.storedPublications).get(),
      throwsA(isA<OpdsCredentialMigrationException>()),
    );
    credentials.failSaveAt = null;
    final book = await db.select(db.storedPublications).getSingle();
    expect(book.sourceId, startsWith('opds:migrated:'));
  });
  test(
    'concurrent queries cannot observe raw sources committed during restore',
    () async {
      final file = await useFile();
      await db.close();
      db = LocalDatabase.forTesting(
        NativeDatabase(file),
        prepareSources: (database) => migrateLegacyOpdsCredentials(
          database,
          credentials: credentials,
          searchScope: scope,
        ),
      );
      await db.customSelect('SELECT 1').get();
      final inserted = Completer<void>();
      final release = Completer<void>();
      final restore = db.restoreWithPreparedSources(() async {
        await db.customStatement(
          'INSERT INTO stored_library_sources (id,kind,name,endpoint,created_at) VALUES (?,?,?,?,?)',
          [oldId, 'opds', 'Imported', currentRoot, 77],
        );
        inserted.complete();
        await release.future;
      });
      await inserted.future;
      var readFinished = false;
      final read = db
          .customSelect('SELECT * FROM stored_library_sources')
          .get()
          .then((rows) {
            readFinished = true;
            return rows;
          });
      await Future<void>.delayed(Duration.zero);
      expect(readFinished, isFalse);
      release.complete();
      await restore;
      final rows = await read;
      expect(rows, hasLength(1));
      expect(
        rows.map((row) => row.data).toString(),
        isNot(contains('private-key')),
      );
    },
  );

  test(
    'partially committed failed restore is sanitized before subsequent reads',
    () async {
      final file = await useFile();
      await db.close();
      db = LocalDatabase.forTesting(
        NativeDatabase(file),
        prepareSources: (database) => migrateLegacyOpdsCredentials(
          database,
          credentials: credentials,
          searchScope: scope,
        ),
      );
      await expectLater(
        db.restoreWithPreparedSources(() async {
          await db.customStatement(
            'INSERT INTO stored_library_sources (id,kind,name,endpoint,created_at) VALUES (?,?,?,?,?)',
            [oldId, 'opds', 'Imported', currentRoot, 77],
          );
          throw StateError('restore failed after committing metadata');
        }),
        throwsStateError,
      );
      final rows = await db
          .customSelect('SELECT * FROM stored_library_sources')
          .get();
      expect(rows, hasLength(1));
      expect(
        rows.map((row) => row.data).toString(),
        isNot(contains('private-key')),
      );
    },
  );
  test('completed migration does not require keychain access for subsequent offline database reads', () async {
    await migrate();
    final after = await snapshot(db);
    credentials.failLoad = true;
    await migrate();
    expect(await snapshot(db), after);
  });

  test('final journal-clear failure leaves safe database and no orphaned old credential', () async {
    credentials.failSaveAt = 3;
    await expectLater(
      migrate(),
      throwsA(isA<OpdsCredentialMigrationException>()),
    );
    final after = await snapshot(db);
    final id = after['stored_library_sources']!.single['id'] as String;
    expect(credentials.values.keys, [id]);
    expect(after.toString(), isNot(contains('private-key')));
    credentials.failLoad = true;
    await migrate();
    expect(await snapshot(db), after);
  });
  test('legacy backup restores through the production gate and exports credential-free metadata', () async {
    await useFile();
    SharedPreferences.setMockInitialValues({
      'search.source-ids': [oldId, 'other'],
    });
    final originalPreferences = await SharedPreferences.getInstance();
    final exporter = LocalLibraryBackup(
      db,
      root: () async => fileRoot!,
      temporary: () async => fileRoot!,
      preferences: () async => originalPreferences,
    );
    final originalArchive = await exporter.create(includeBooks: true);
    final oldZip = ZipDecoder().decodeBytes(
      await File.fromUri(originalArchive).readAsBytes(),
    );
    expect(
      oldZip.files.any(
        (file) =>
            file.isFile &&
            utf8
                .decode(file.content as List<int>, allowMalformed: true)
                .contains('old-private-key'),
      ),
      isTrue,
    );
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final restoredCredentials = _Credentials();
    final restoredScope = SharedPreferencesSearchScopeRepository(
      preferences: () async => preferences,
    );
    final restored = LocalDatabase.forTesting(
      NativeDatabase(File('${fileRoot!.path}/restored.sqlite')),
      prepareSources: (database) => migrateLegacyOpdsCredentials(
        database,
        credentials: restoredCredentials,
        searchScope: restoredScope,
      ),
    );
    try {
      final importer = LocalLibraryBackup(
        restored,
        root: () async => Directory('${fileRoot!.path}/restored'),
        temporary: () async => fileRoot!,
        preferences: () async => preferences,
      );
      final plan = await importer.inspect(originalArchive);
      final result = await importer.restore(plan.id);
      expect(result.addedBooks, 1);
      final rows = await snapshot(restored);
      final id = rows['stored_library_sources']!.single['id'] as String;
      expect(rows.toString(), isNot(contains('private-key')));
      expect(
        rows['stored_reading_progresses'],
        (await snapshot(db))['stored_reading_progresses'],
      );
      expect(await restoredScope.load(), {id, 'other'});
      expect(restoredCredentials.values.keys, [id]);
      expect(restoredCredentials.values[id]!.username, isEmpty);
      final managed =
          rows['stored_publication_assets']!.singleWhere(
                (row) => row['id'] == 'managed',
              )['location']
              as String;
      expect(
        await File.fromUri(Uri.parse(managed)).readAsString(),
        'managed-original',
      );
      final beforeRepeat = restoredCredentials.values[id]!;
      await restoredCredentials.save(
        id,
        OpdsCredentials(
          username: 'current-user',
          password: 'current-password',
          url: beforeRepeat.url,
          migrationPreviousIds: beforeRepeat.migrationPreviousIds,
        ),
      );
      await restored.customStatement(
        'UPDATE stored_library_sources SET name = ?, endpoint = ? WHERE id = ?',
        ['Renamed catalog', 'https://public.test/catalog', id],
      );
      final repeatedPlan = await importer.inspect(originalArchive);
      await importer.restore(repeatedPlan.id);
      final repeated = await snapshot(restored);
      expect(repeated['stored_library_sources'], [
        {
          ...rows['stored_library_sources']!.single,
          'name': 'Renamed catalog',
          'endpoint': 'https://public.test/catalog',
        },
      ]);
      expect(restoredCredentials.values.keys, [id]);
      expect(restoredCredentials.values[id]!.username, 'current-user');
      expect(restoredCredentials.values[id]!.password, 'current-password');
      expect(repeated.toString(), isNot(contains('private-key')));
      final repeatedVault = restoredCredentials.values[id]!.url!;
      for (final item in beforeRepeat.url!.origins) {
        for (final entry in item.secrets.entries) {
          expect(
            repeatedVault.reveal(
              Uri.parse('${item.origin}/api/opds/${entry.key}'),
            ),
            Uri.parse('${item.origin}/api/opds/${entry.value}'),
          );
        }
      }
      final safeArchive = await importer.create(includeBooks: true);
      final safeZip = ZipDecoder().decodeBytes(
        await File.fromUri(safeArchive).readAsBytes(),
      );
      for (final file in safeZip.files.where((file) => file.isFile)) {
        expect(
          utf8.decode(file.content as List<int>, allowMalformed: true),
          isNot(contains('private-key')),
        );
      }
    } finally {
      await restored.close();
    }
  });

  test('per-file CDN credential is moved to the vault without changing signed query bytes', () async {
    final raw = Uri.parse(
      'https://cdn.test/book.epub?token=per-file-private-key&sig=a%2fb+z',
    );
    await db.customStatement(
      'INSERT INTO stored_publication_assets VALUES (?,?,?,?,?,?)',
      [
        'cdn',
        'book',
        'remoteAcquisition',
        raw.toString(),
        'application/epub+zip',
        99,
      ],
    );
    await migrate();
    final rows = await snapshot(db);
    final id = rows['stored_library_sources']!.single['id'] as String;
    final asset = rows['stored_publication_assets']!.singleWhere(
      (row) => row['id'] == 'cdn',
    );
    final safe = Uri.parse(asset['location'] as String);
    expect(safe.toString(), isNot(contains('per-file-private-key')));
    final restored = credentials.values[id]!.url!.reveal(safe);
    expect(restored, raw);
    expect(restored.query, raw.query);
  });
}
