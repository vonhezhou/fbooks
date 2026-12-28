import '../../support/drop_publication_version_tables.dart';

import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/opds/opds_acquisition_importer.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/opds/opds_credentials_repository.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';

import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_metadata_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:flutter_test/flutter_test.dart';

const empty = PublicationMetadataOverrides.empty();
const source = LibrarySource(
  id: 'local',
  kind: LibrarySourceKind.local,
  name: 'Local',
);
Publication original({
  String title = 'Source title',
  List<String> authors = const ['Source author'],
}) => Publication(
  id: 'book',
  source: source,
  title: title,
  authors: authors,
  format: PublicationFormat.text,
  publisher: 'Source publisher',
  description: 'Source description',
);

void _repositoryTests() {
  late LocalDatabase db;
  late DriftPublicationRepository books;
  late DriftPublicationMetadataRepository edits;
  setUp(() async {
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    books = DriftPublicationRepository(db);
    edits = DriftPublicationMetadataRepository(db);
    await books.save(original());
  });
  tearDown(() => db.close());

  test('source refresh and asset/inspection copies preserve independent overrides and clear restores latest source', () async {
    final own = PublicationMetadataOverrides(
      values: {
        PublicationMetadataField.title: 'My title',
        PublicationMetadataField.description: null,
        PublicationMetadataField.authors: <String>[],
      },
      rating: 4,
    );
    await edits.save(publicationId: 'book', expected: empty, updated: own);
    await books.save(
      original(title: 'Refreshed title', authors: ['New author']),
    );
    var result = (await books.findById('book'))!;
    expect(result.title, 'My title');
    expect(result.authors, isEmpty);
    expect(result.description, isNull);
    expect(result.rating, 4);
    expect(result.publisher, 'Source publisher');
    expect(result.withoutMetadataOverrides().title, 'Refreshed title');
    await books.save(
      const PublicationMetadataPatch(title: 'Repaired source').applyTo(result),
    );
    result = (await books.findById('book'))!;
    expect(result.title, 'My title');
    expect(result.withoutMetadataOverrides().title, 'Repaired source');
    await edits.save(publicationId: 'book', expected: own, updated: empty);
    result = (await books.findById('book'))!;
    expect(result.title, 'Repaired source');
    expect(result.authors, ['New author']);
    expect(result.description, 'Source description');
    expect(result.rating, isNull);
  });
  test('actual OPDS refresh returns effective user values and retains source and asset identity without downloading', () async {
    final remote = Uri.parse('https://books.example.test/book.epub');
    final existing = Publication(
      id: 'book',
      source: source,
      title: 'Source title',
      format: PublicationFormat.epub,
      assets: [
        PublicationAsset(
          id: 'remote',
          publicationId: 'book',
          kind: PublicationAssetKind.remoteAcquisition,
          location: remote,
        ),
        PublicationAsset(
          id: 'file',
          publicationId: 'book',
          kind: PublicationAssetKind.managedFile,
          location: Uri.file('/unused/book.epub'),
        ),
      ],
    );
    await books.save(existing);
    final own = PublicationMetadataOverrides(
      rating: 5,
      values: {PublicationMetadataField.title: 'My title'},
    );
    await edits.save(publicationId: 'book', expected: empty, updated: own);
    final fetcher = _NoDownloadExpected();
    final refreshed =
        await OpdsAcquisitionImporter(
          books,
          fetcher,
          _NoAssetWriteExpected(),
          credentialsRepository: _NoCredentialsExpected(),
        ).acquire(
          source: const LibrarySource(
            id: 'opds',
            kind: LibrarySourceKind.opds,
            name: 'OPDS',
          ),
          publication: const OpdsPublication(
            title: 'New remote title',
            authors: ['New author'],
            acquisitions: [],
          ),
          acquisition: OpdsAcquisition(
            href: remote,
            mediaType: 'application/epub+zip',
          ),
        );
    expect(refreshed.id, 'book');
    expect(refreshed.title, 'My title');
    expect(refreshed.rating, 5);
    expect(refreshed.authors, ['New author']);
    expect(refreshed.withoutMetadataOverrides().title, 'New remote title');
    expect(refreshed.assets.map((asset) => asset.id), ['remote', 'file']);
  });

  test('stale metadata edit conflicts, retry is idempotent, missing records cannot be recreated', () async {
    final first = PublicationMetadataOverrides(rating: 3);
    await edits.save(publicationId: 'book', expected: empty, updated: first);
    await edits.save(publicationId: 'book', expected: empty, updated: first);
    await expectLater(
      edits.save(
        publicationId: 'book',
        expected: empty,
        updated: PublicationMetadataOverrides(rating: 5),
      ),
      throwsA(isA<PublicationMetadataConflict>()),
    );
    expect((await books.findById('book'))!.rating, 3);
    await books.delete('book');
    await expectLater(
      edits.save(publicationId: 'book', expected: first, updated: empty),
      throwsStateError,
    );
    expect(await books.listPublications(), isEmpty);
  });
  test(
    'write failure rolls back source and overrides and permits retry',
    () async {
      final updated = PublicationMetadataOverrides(
        rating: 5,
        values: {PublicationMetadataField.publisher: 'User publisher'},
      );
      await db.customStatement('PRAGMA query_only=ON');
      await expectLater(
        edits.save(publicationId: 'book', expected: empty, updated: updated),
        throwsA(anything),
      );
      expect((await books.findById('book'))!.rating, isNull);
      await db.customStatement('PRAGMA query_only=OFF');
      await edits.save(
        publicationId: 'book',
        expected: empty,
        updated: updated,
      );
      expect((await books.findById('book'))!.publisher, 'User publisher');
    },
  );
  test('watchers receive effective metadata and ratings without changing source values', () async {
    final changed = books.watchPublications().firstWhere(
      (rows) => rows.single.rating == 2,
    );
    await edits.save(
      publicationId: 'book',
      expected: empty,
      updated: PublicationMetadataOverrides(
        rating: 2,
        values: {PublicationMetadataField.title: 'Changed'},
      ),
    );
    final result = (await changed).single;
    expect(result.title, 'Changed');
    expect(result.withoutMetadataOverrides().title, 'Source title');
  });
}

void main() {
  group('repository', _repositoryTests);
  test('v13 file migration and process reopen keep metadata and existing book identity', () async {
    final root = await Directory.systemTemp.createTemp(
      'fbooks-metadata-migration-',
    );
    addTearDown(() => root.delete(recursive: true));
    final file = File('${root.path}/library.sqlite');
    final old = LocalDatabase.forTesting(NativeDatabase(file));
    final oldBooks = DriftPublicationRepository(old);
    await oldBooks.save(original());
    await old.customStatement(
      'ALTER TABLE stored_publications DROP COLUMN metadata_json',
    );
    await old.customStatement(
      'ALTER TABLE stored_publications DROP COLUMN user_metadata_json',
    );
    await dropPublicationVersionTables(old);
    await old.customStatement(
      'ALTER TABLE stored_library_sources DROP COLUMN plugin_manifest',
    );
    await old.customStatement('PRAGMA user_version=13');
    await old.customStatement(
      'ALTER TABLE stored_reading_annotations DROP COLUMN anchor_proof',
    );
    await old.close();
    var reopened = LocalDatabase.forTesting(NativeDatabase(file));
    var repo = DriftPublicationRepository(reopened);
    expect((await repo.findById('book'))!.title, 'Source title');
    final own = PublicationMetadataOverrides(
      rating: 5,
      values: {
        PublicationMetadataField.language: 'zh',
        PublicationMetadataField.publishedAt: DateTime(2024, 2, 29),
        PublicationMetadataField.seriesNumber: '1.5',
      },
    );
    await DriftPublicationMetadataRepository(reopened)
        .save(publicationId: 'book', expected: empty, updated: own);
    await reopened.close();
    reopened = LocalDatabase.forTesting(NativeDatabase(file));
    repo = DriftPublicationRepository(reopened);
    final result = (await repo.findById('book'))!;
    expect(result.rating, 5);
    expect(result.language, 'zh');
    expect(result.seriesNumber, '1.5');
    expect(result.publishedAt, DateTime(2024, 2, 29));
    await reopened.close();
  });
}

class _NoDownloadExpected implements RemoteAssetFetcher {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Metadata refresh must not access external I/O');
}

class _NoAssetWriteExpected implements ManagedAssetStore {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('No asset write expected');
}

class _NoCredentialsExpected implements OpdsCredentialsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('No credentials read expected');
}
