import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/drift_book_collection_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LocalDatabase database;
  late DriftBookCollectionRepository repository;

  void openDatabase() {
    database = LocalDatabase.forTesting(NativeDatabase.memory());
    repository = DriftBookCollectionRepository(database);
    addTearDown(database.close);
  }

  Future<void> seedBook(String id) => DriftPublicationRepository(database).save(
    Publication(
      id: id,
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Library',
      ),
      title: id,
      format: PublicationFormat.text,
    ),
  );

  for (final failure in ['second-member', 'missing-book', 'read-only']) {
    test('new collection rolls back $failure and retries atomically', () async {
      openDatabase();
      await seedBook('first');
      if (failure != 'missing-book') await seedBook('second');
      final collection = BookCollection(
        id: 'new',
        name: 'New collection',
        kind: BookCollectionKind.custom,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      if (failure == 'second-member') {
        await database.customStatement(
          "CREATE TRIGGER fail_new_second BEFORE INSERT ON stored_collection_publications WHEN NEW.publication_id = 'second' BEGIN SELECT RAISE(ABORT, 'second member failure'); END",
        );
      } else if (failure == 'read-only') {
        await database.customStatement('PRAGMA query_only=ON');
      }
      await expectLater(
        repository.createWithPublications(collection, {'first', 'second'}),
        throwsA(
          failure == 'missing-book'
              ? isA<StateError>()
              : predicate(
                  (Object error) => '$error'.contains(
                    failure == 'second-member'
                        ? 'second member failure'
                        : 'readonly',
                  ),
                ),
        ),
      );
      expect(await repository.findById(collection.id), isNull);
      expect(await repository.listPublicationIds(collection.id), isEmpty);
      if (failure == 'second-member') {
        await database.customStatement('DROP TRIGGER fail_new_second');
      } else if (failure == 'read-only') {
        await database.customStatement('PRAGMA query_only=OFF');
      } else {
        await seedBook('second');
      }
      await repository.createWithPublications(collection, {'first', 'second'});
      expect((await repository.listCollections()).single.name, collection.name);
      expect(
        await repository.listPublicationIds(collection.id),
        unorderedEquals(['first', 'second']),
      );
      await expectLater(
        repository.createWithPublications(collection, {'first', 'second'}),
        throwsStateError,
      );
      expect(await repository.listCollections(), hasLength(1));
    });
  }

  test(
    'new collection cannot replace an existing collection or its members',
    () async {
      openDatabase();
      await seedBook('first');
      final existing = BookCollection(
        id: 'existing',
        name: 'Keep original',
        kind: BookCollectionKind.custom,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      await repository.createWithPublications(existing, {'first'});
      await expectLater(
        repository.createWithPublications(
          BookCollection(
            id: existing.id,
            name: 'Must not replace',
            kind: existing.kind,
            createdAt: existing.createdAt,
            updatedAt: existing.updatedAt,
          ),
          {},
        ),
        throwsStateError,
      );
      expect((await repository.findById(existing.id))!.name, existing.name);
      expect(await repository.listPublicationIds(existing.id), ['first']);
    },
  );

  test('batch add rolls back earlier members and system creation, then retries idempotently', () async {
    openDatabase();
    await seedBook('first');
    await expectLater(
      repository.setPublications(SystemBookCollections.favorites, {
        'first',
        'second',
      }, included: true),
      throwsStateError,
    );
    expect(
      await repository.listPublicationIds(SystemBookCollections.favorites),
      isEmpty,
    );
    expect(await repository.findById(SystemBookCollections.favorites), isNull);
    await seedBook('second');
    for (var i = 0; i < 2; i++) {
      await repository.setPublications(SystemBookCollections.favorites, {
        'first',
        'second',
      }, included: true);
    }
    expect(
      await repository.listPublicationIds(SystemBookCollections.favorites),
      unorderedEquals(['first', 'second']),
    );
  });

  test(
    'batch remove rolls back earlier deletes when a later delete fails',
    () async {
      openDatabase();
      await seedBook('first');
      await seedBook('second');
      await repository.setPublications(SystemBookCollections.favorites, {
        'first',
        'second',
      }, included: true);
      await database.customStatement(
        "CREATE TRIGGER fail_member_delete BEFORE DELETE ON stored_collection_publications WHEN OLD.publication_id = 'second' BEGIN SELECT RAISE(ABORT, 'membership failure'); END",
      );
      await expectLater(
        repository.setPublications(SystemBookCollections.favorites, {
          'first',
          'second',
        }, included: false),
        throwsA(
          predicate((Object error) => '$error'.contains('membership failure')),
        ),
      );
      expect(
        await repository.listPublicationIds(SystemBookCollections.favorites),
        unorderedEquals(['first', 'second']),
      );
      await database.customStatement('DROP TRIGGER fail_member_delete');
      await repository.setPublications(SystemBookCollections.favorites, {
        'first',
        'second',
      }, included: false);
      expect(
        await repository.listPublicationIds(SystemBookCollections.favorites),
        isEmpty,
      );
      expect(
        await repository.findById(SystemBookCollections.favorites),
        isNotNull,
      );
    },
  );

  test('empty batch is a no-op and read-only failure can retry without clearing the library', () async {
    openDatabase();
    await seedBook('first');
    await repository.setPublications(
      SystemBookCollections.favorites,
      {},
      included: true,
    );
    expect(await repository.findById(SystemBookCollections.favorites), isNull);
    await database.customStatement('PRAGMA query_only = ON');
    await expectLater(
      repository.setPublications(SystemBookCollections.favorites, {
        'first',
      }, included: true),
      throwsA(predicate((Object error) => '$error'.contains('readonly'))),
    );
    expect(
      await repository.listPublicationIds(SystemBookCollections.favorites),
      isEmpty,
    );
    await database.customStatement('PRAGMA query_only = OFF');
    await repository.setPublications(SystemBookCollections.favorites, {
      'first',
    }, included: true);
    expect(
      await repository.listPublicationIds(SystemBookCollections.favorites),
      ['first'],
    );
    expect(
      (await DriftPublicationRepository(database).listPublications()).single.id,
      'first',
    );
  });

  test('custom collection deletion clears its memberships atomically and preserves books', () async {
    openDatabase();
    await seedBook('first');
    final collection = BookCollection(
      id: 'custom',
      name: 'Custom',
      kind: BookCollectionKind.custom,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    await repository.save(collection);
    await repository.addPublication(collection.id, 'first');
    await database.customStatement(
      "CREATE TRIGGER fail_collection_delete BEFORE DELETE ON stored_book_collections WHEN OLD.id = 'custom' BEGIN SELECT RAISE(ABORT, 'collection failure'); END",
    );
    await expectLater(
      repository.delete(collection.id),
      throwsA(
        predicate((Object error) => '$error'.contains('collection failure')),
      ),
    );
    expect(await repository.findById(collection.id), isNotNull);
    expect(await repository.listPublicationIds(collection.id), ['first']);
    await database.customStatement('DROP TRIGGER fail_collection_delete');
    await repository.delete(collection.id);
    expect(await repository.findById(collection.id), isNull);
    expect(await repository.listPublicationIds(collection.id), isEmpty);
    expect(
      (await DriftPublicationRepository(database).listPublications()).single.id,
      'first',
    );
    await expectLater(
      repository.setPublications(collection.id, {'first'}, included: true),
      throwsStateError,
    );
  });

  test('persists a custom collection and its publication membership', () async {
    openDatabase();
    const publication = Publication(
      id: 'book-1',
      source: LibrarySource(
        id: 'local-library',
        kind: LibrarySourceKind.local,
        name: 'Local library',
      ),
      title: 'A local book',
      format: PublicationFormat.epub,
    );
    await DriftPublicationRepository(database).save(publication);
    final collection = BookCollection(
      id: 'collection-1',
      name: 'Summer reading',
      description: 'Books for the holiday.',
      kind: BookCollectionKind.custom,
      createdAt: DateTime(2026, 8, 27),
      updatedAt: DateTime(2026, 8, 27),
    );

    await repository.save(collection);
    await repository.addPublication(collection.id, publication.id);

    final collections = await repository.listCollections();
    expect(collections, hasLength(1));
    expect(collections.single.name, collection.name);
    expect(collections.single.description, collection.description);
    expect(await repository.listPublicationIds(collection.id), [
      publication.id,
    ]);
  });

  test('creates a built-in collection when a book is added to it', () async {
    openDatabase();
    const publication = Publication(
      id: 'book-2',
      source: LibrarySource(
        id: 'local-library',
        kind: LibrarySourceKind.local,
        name: 'Local library',
      ),
      title: 'A comic',
      format: PublicationFormat.comicArchive,
    );
    await DriftPublicationRepository(database).save(publication);

    await repository.addPublication(
      SystemBookCollections.favorites,
      publication.id,
    );

    expect(
      await repository.listPublicationIds(SystemBookCollections.favorites),
      [publication.id],
    );
    expect(
      (await repository.findById(SystemBookCollections.favorites))?.kind,
      BookCollectionKind.system,
    );
  });

  test('exposes the three non-overlapping system collections', () {
    expect(SystemBookCollections.all.map((collection) => collection.id), [
      SystemBookCollections.readLater,
      SystemBookCollections.favorites,
      SystemBookCollections.finished,
    ]);
    expect(SystemBookCollections.all.map((collection) => collection.name), [
      'Read later',
      'Favorites',
      'Finished',
    ]);
  });

  test('removes the retired Saved system collection during v4 migration', () async {
    final migratedDatabase = LocalDatabase.forTesting(
      NativeDatabase.memory(
        setup: (rawDatabase) {
          rawDatabase
            ..execute(
              'CREATE TABLE stored_library_sources (id TEXT PRIMARY KEY, kind TEXT NOT NULL, name TEXT NOT NULL, endpoint TEXT, created_at INTEGER NOT NULL)',
            )
            ..execute('''
              CREATE TABLE stored_publications (
                id TEXT NOT NULL PRIMARY KEY,
                source_id TEXT NOT NULL,
                title TEXT NOT NULL,
                authors_json TEXT NOT NULL DEFAULT '[]',
                format TEXT NOT NULL,
                description TEXT,
                cover_uri TEXT,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL
              )
            ''')
            ..execute('''
              CREATE TABLE stored_book_collections (
                id TEXT NOT NULL PRIMARY KEY,
                name TEXT NOT NULL,
                kind TEXT NOT NULL,
                description TEXT,
                cover_uri TEXT,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL
              )
            ''')
            ..execute('''
              CREATE TABLE stored_collection_publications (
                collection_id TEXT NOT NULL,
                publication_id TEXT NOT NULL,
                created_at INTEGER NOT NULL,
                PRIMARY KEY (collection_id, publication_id)
              )
            ''')
            ..execute("""
              INSERT INTO stored_book_collections
                (id, name, kind, created_at, updated_at)
              VALUES ('system:saved', 'Saved', 'system', 0, 0)
            """)
            ..execute("""
              INSERT INTO stored_book_collections
                (id, name, kind, created_at, updated_at)
              VALUES ('system:favorites', 'Favorites', 'system', 0, 0)
            """)
            ..execute("""
              INSERT INTO stored_collection_publications
                (collection_id, publication_id, created_at)
              VALUES ('system:saved', 'book-1', 0)
            """)
            ..execute(
              'CREATE TABLE stored_reading_progresses (publication_id TEXT NOT NULL PRIMARY KEY, locator_type TEXT NOT NULL, locator_value TEXT NOT NULL, updated_at INTEGER NOT NULL)',
            )
            ..execute('PRAGMA user_version = 4');
        },
      ),
    );
    addTearDown(migratedDatabase.close);

    expect(
      await migratedDatabase
          .customSelect(
            "SELECT id FROM stored_book_collections WHERE id = 'system:saved'",
          )
          .get(),
      isEmpty,
    );
    expect(
      await migratedDatabase
          .customSelect(
            "SELECT collection_id FROM stored_collection_publications WHERE collection_id = 'system:saved'",
          )
          .get(),
      isEmpty,
    );
    expect(
      await migratedDatabase
          .customSelect(
            "SELECT id FROM stored_book_collections WHERE id = 'system:favorites'",
          )
          .get(),
      hasLength(1),
    );
    final publicationColumns = await migratedDatabase
        .customSelect('PRAGMA table_info(stored_publications)')
        .get();
    expect(
      publicationColumns.map((column) => column.data['name']),
      containsAll(['published_at', 'tags_json']),
    );
  });
}
