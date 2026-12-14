import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:fbooks/data/persistence/source_preparation_gate.dart';
import 'package:fbooks/data/storage/ios_managed_asset_relocation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

part 'local_database.g.dart';

class StoredLibrarySources extends Table {
  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get name => text()();
  TextColumn get endpoint => text().nullable()();
  TextColumn get pluginManifest => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StoredPublications extends Table {
  TextColumn get id => text()();
  TextColumn get sourceId => text().references(StoredLibrarySources, #id)();
  TextColumn get title => text()();
  TextColumn get authorsJson => text().withDefault(const Constant('[]'))();
  TextColumn get format => text()();
  TextColumn get description => text().nullable()();
  TextColumn get coverUri => text().nullable()();
  DateTimeColumn get publishedAt => dateTime().nullable()();
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();
  TextColumn get metadataJson => text().withDefault(const Constant('{}'))();
  TextColumn get userMetadataJson => text().withDefault(const Constant('{}'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StoredReadingProgresses extends Table {
  TextColumn get publicationId => text().references(StoredPublications, #id)();
  TextColumn get locatorType => text()();
  TextColumn get locatorValue => text()();
  RealColumn get progression => real().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {publicationId};
}

class StoredKavitaSyncs extends Table {
  TextColumn get publicationId => text().customConstraint(
    'NOT NULL REFERENCES stored_publications(id) ON DELETE CASCADE',
  )();
  TextColumn get recordJson => text()();
  @override
  Set<Column<Object>> get primaryKey => {publicationId};
}

class StoredReadingBookmarks extends Table {
  TextColumn get id => text()();
  TextColumn get publicationId => text().references(StoredPublications, #id)();
  TextColumn get name => text()();
  TextColumn get locatorType => text()();
  TextColumn get locatorValue => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StoredReadingAnnotations extends Table {
  TextColumn get id => text()();
  TextColumn get publicationId => text().references(StoredPublications, #id)();
  TextColumn get locatorType => text()();
  TextColumn get locatorValue => text()();
  TextColumn get quote => text()();
  TextColumn get anchorProof => text().nullable()();
  TextColumn get color => text()();
  TextColumn get note => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StoredPublicationAssets extends Table {
  TextColumn get id => text()();
  TextColumn get publicationId => text().references(StoredPublications, #id)();
  TextColumn get kind => text()();
  TextColumn get location => text()();
  TextColumn get mediaType => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StoredAudioTracks extends Table {
  TextColumn get id => text()();
  TextColumn get assetId => text().nullable()();
  TextColumn get publicationId =>
      text().references(StoredPublications, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get sourceLocation => text().nullable()();
  TextColumn get revision => text()();
  IntColumn get sortIndex => integer()();
  IntColumn get durationMs => integer()();
  IntColumn get positionMs => integer().withDefault(const Constant(0))();
  RealColumn get rate => real().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {publicationId, revision},
  ];
}

class StoredPublicationVersions extends Table {
  TextColumn get id => text()();
  TextColumn get publicationId =>
      text().customConstraint('NOT NULL REFERENCES stored_publications(id)')();
  TextColumn get format => text()();
  TextColumn get sourceSha256 => text()();
  TextColumn get location => text().nullable()();
  TextColumn get fileName => text()();
  IntColumn get byteLength => integer()();
  IntColumn get sequence => integer().withDefault(const Constant(0))();
  TextColumn get sourceLocation => text().nullable()();
  TextColumn get structureJson => text().withDefault(const Constant('{}'))();
  BoolColumn get retained => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {publicationId, sourceSha256},
  ];
}

class StoredPublicationVersionHeads extends Table {
  TextColumn get publicationId =>
      text().customConstraint('NOT NULL REFERENCES stored_publications(id)')();
  TextColumn get versionId => text().customConstraint(
    'NOT NULL REFERENCES stored_publication_versions(id)',
  )();
  IntColumn get generation => integer()();

  @override
  Set<Column<Object>> get primaryKey => {publicationId};
}

class StoredVersionProgresses extends Table {
  TextColumn get publicationId =>
      text().customConstraint('NOT NULL REFERENCES stored_publications(id)')();
  TextColumn get versionId => text().customConstraint(
    'NOT NULL REFERENCES stored_publication_versions(id)',
  )();
  TextColumn get locatorType => text()();
  TextColumn get locatorValue => text()();
  RealColumn get progression => real().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {publicationId, versionId};
}

class StoredAnnotationVersionBindings extends Table {
  TextColumn get id => text()();
  TextColumn get publicationId =>
      text().customConstraint('NOT NULL REFERENCES stored_publications(id)')();
  TextColumn get annotationId => text()();
  TextColumn get versionId => text().customConstraint(
    'NOT NULL REFERENCES stored_publication_versions(id)',
  )();
  TextColumn get locatorType => text()();
  TextColumn get locatorValue => text()();
  TextColumn get quote => text()();
  TextColumn get anchorProof => text()();
  TextColumn get originalJson => text()();
  TextColumn get previousId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get revokedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StoredPublicationVersionOperations extends Table {
  TextColumn get id => text()();
  TextColumn get publicationId =>
      text().customConstraint('NOT NULL REFERENCES stored_publications(id)')();
  TextColumn get kind => text()();
  TextColumn get state => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StoredBookCollections extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get kind => text()();
  TextColumn get description => text().nullable()();
  TextColumn get coverUri => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StoredCollectionPublications extends Table {
  TextColumn get collectionId =>
      text().references(StoredBookCollections, #id)();
  TextColumn get publicationId => text().references(StoredPublications, #id)();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {collectionId, publicationId};
}

class StoredBackupRestores extends Table {
  TextColumn get id => text()();
  TextColumn get pendingJson => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StoredReadingSessions extends Table {
  TextColumn get id => text()();
  TextColumn get publicationId => text().references(StoredPublications, #id)();
  IntColumn get generation => integer()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  IntColumn get durationMs => integer()();
  IntColumn get pagesRead => integer()();
  IntColumn get pageIndex => integer().nullable()();
  IntColumn get pageCount => integer().nullable()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StoredReadingStatisticsStates extends Table {
  IntColumn get id => integer()();
  IntColumn get generation => integer()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    StoredLibrarySources,
    StoredPublications,
    StoredReadingProgresses,
    StoredKavitaSyncs,
    StoredReadingBookmarks,
    StoredReadingAnnotations,
    StoredPublicationAssets,
    StoredBookCollections,
    StoredCollectionPublications,
    StoredBackupRestores,
    StoredReadingSessions,
    StoredReadingStatisticsStates,
    StoredAudioTracks,
    StoredPublicationVersions,
    StoredPublicationVersionHeads,
    StoredVersionProgresses,
    StoredAnnotationVersionBindings,
    StoredPublicationVersionOperations,
  ],
)
class LocalDatabase extends _$LocalDatabase {
  factory LocalDatabase({
    Future<void> Function(DatabaseConnectionUser)? prepareSources,
  }) => LocalDatabase._(
    driftDatabase(name: 'fbooks'),
    SourcePreparationGate(),
    Platform.isIOS ? _iosManagedRoot : null,
    prepareSources,
  );

  factory LocalDatabase.forTesting(
    QueryExecutor executor, {
    Future<Directory> Function()? relocationRoot,
    Future<void> Function(DatabaseConnectionUser)? prepareSources,
  }) => LocalDatabase._(
    executor,
    SourcePreparationGate(),
    relocationRoot,
    prepareSources,
  );

  LocalDatabase._(
    QueryExecutor executor,
    this._sourcePreparation,
    this._relocationRoot,
    Future<void> Function(DatabaseConnectionUser)? prepareSources,
  ) : super(executor.interceptWith(_sourcePreparation)) {
    if (prepareSources != null) {
      _sourcePreparation.prepare = () => prepareSources(this);
    }
  }

  final Future<Directory> Function()? _relocationRoot;
  final SourcePreparationGate _sourcePreparation;

  Future<T> restoreWithPreparedSources<T>(Future<T> Function() restore) async {
    if (_sourcePreparation.prepare == null) return restore();
    await customSelect('SELECT 1').get();
    return _sourcePreparation.duringRestore(restore);
  }

  static Future<Directory> _iosManagedRoot() async => Directory(
    path.join((await getApplicationSupportDirectory()).path, 'fbooks'),
  );

  @override
  int get schemaVersion => 18;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => migrator.createAll(),
    onUpgrade: (migrator, from, to) async {
      if (from < 1 || from > 17 || to > 18) {
        throw StateError('Unsupported database migration: $from -> $to.');
      }
      if (from == 1) {
        await migrator.createTable(storedPublicationAssets);
      }
      if (from <= 2) {
        await migrator.addColumn(
          storedLibrarySources,
          storedLibrarySources.endpoint,
        );
      }
      if (from <= 3) {
        await migrator.createTable(storedBookCollections);
        await migrator.createTable(storedCollectionPublications);
      }
      if (from <= 4) {
        await customStatement(
          "DELETE FROM stored_collection_publications WHERE collection_id = 'system:saved'",
        );
        await customStatement(
          "DELETE FROM stored_book_collections WHERE id = 'system:saved'",
        );
      }
      if (from <= 5) {
        await migrator.addColumn(
          storedPublications,
          storedPublications.publishedAt,
        );
        await migrator.addColumn(
          storedPublications,
          storedPublications.tagsJson,
        );
      }
      if (from <= 6) {
        await migrator.addColumn(
          storedReadingProgresses,
          storedReadingProgresses.progression,
        );
      }
      if (from <= 7) {
        await migrator.createTable(storedReadingBookmarks);
      }
      if (from <= 8) {
        await migrator.createTable(storedReadingAnnotations);
      }
      if (from <= 9) {
        await migrator.createTable(storedBackupRestores);
      }
      if (from <= 10) {
        await migrator.createTable(storedReadingSessions);
        await migrator.createTable(storedReadingStatisticsStates);
      }
      if (from <= 11) {
        await migrator.createTable(storedAudioTracks);
      }
      if (from == 12) {
        await migrator.addColumn(storedAudioTracks, storedAudioTracks.assetId);
        await customStatement('UPDATE stored_audio_tracks SET asset_id = id');
      }
      if (from <= 13) {
        await migrator.addColumn(
          storedPublications,
          storedPublications.metadataJson,
        );
        await migrator.addColumn(
          storedPublications,
          storedPublications.userMetadataJson,
        );
      }
      // v8 及更早的库在上方新建整张批注表，已经含有此可空列。
      // 迁移不从当前文件补造旧记录的来源证明。
      if (from >= 9 && from < 15 && to >= 15) {
        await migrator.addColumn(
          storedReadingAnnotations,
          storedReadingAnnotations.anchorProof,
        );
      }
      if (from < 16 && to >= 16) {
        await migrator.createTable(storedPublicationVersions);
        await migrator.createTable(storedPublicationVersionHeads);
        await migrator.createTable(storedVersionProgresses);
        await migrator.createTable(storedAnnotationVersionBindings);
        await migrator.createTable(storedPublicationVersionOperations);
      }
      if (from < 18 && to >= 18) {
        await migrator.addColumn(
          storedLibrarySources,
          storedLibrarySources.pluginManifest,
        );
      }
      if (from < 17 && to >= 17) {
        await migrator.createTable(storedKavitaSyncs);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      final root = _relocationRoot;
      if (root != null) {
        await relocateIosManagedAssets(this, await root());
      }
    },
  );
}
