import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/drift_book_collection_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LocalDatabase database;
  late DriftPublicationRepository publicationRepository;

  setUp(() {
    database = LocalDatabase.forTesting(NativeDatabase.memory());
    publicationRepository = DriftPublicationRepository(database);
  });

  tearDown(() => database.close());

  test('importing books retains the existing source creation time', () async {
    final createdAt = DateTime(2020, 1, 2);
    await database
        .into(database.storedLibrarySources)
        .insert(
          StoredLibrarySourcesCompanion.insert(
            id: 'mansou:example',
            kind: LibrarySourceKind.mansou.name,
            name: 'Original server',
            createdAt: createdAt,
          ),
        );
    final source = LibrarySource(
      id: 'mansou:example',
      kind: LibrarySourceKind.mansou,
      name: 'Current server',
      endpoint: Uri.parse('https://books.example.org/'),
    );

    for (final id in ['first-book', 'second-book']) {
      await publicationRepository.save(
        Publication(
          id: id,
          source: source,
          title: id,
          format: PublicationFormat.epub,
        ),
      );
    }

    final stored = await database
        .select(database.storedLibrarySources)
        .getSingle();
    expect(stored.createdAt, createdAt);
    expect(stored.name, source.name);
    expect(stored.endpoint, source.endpoint.toString());
    expect(await publicationRepository.listPublications(), hasLength(2));
  });

  test(
    'merged books can share a content identity without breaking lookup',
    () async {
      final identity = Uri.parse('fbooks-shared://sha256/text/same-content');
      for (final id in ['book-one', 'book-two']) {
        await publicationRepository.save(
          Publication(
            id: id,
            source: const LibrarySource(
              id: 'local',
              kind: LibrarySourceKind.local,
              name: 'Local',
            ),
            title: id,
            format: PublicationFormat.text,
            assets: [
              PublicationAsset(
                id: 'shared-$id',
                publicationId: id,
                kind: PublicationAssetKind.importedSource,
                location: identity,
              ),
            ],
          ),
        );
      }
      final found = await publicationRepository.findByAssetLocation(identity);
      expect(found?.id, isIn(['book-one', 'book-two']));
      expect(await publicationRepository.listPublications(), hasLength(2));
    },
  );

  test(
    'deletes a publication with its progress, assets, and memberships',
    () async {
      final publication = Publication(
        id: 'book-1',
        source: LibrarySource(
          id: 'local-library',
          kind: LibrarySourceKind.local,
          name: 'Local library',
        ),
        title: 'A local book',
        format: PublicationFormat.epub,
        assets: [
          PublicationAsset(
            id: 'book-1-file',
            publicationId: 'book-1',
            kind: PublicationAssetKind.localFile,
            location: Uri(scheme: 'file', path: '/books/book-1.epub'),
          ),
        ],
      );
      await publicationRepository.save(publication);
      final progressRepository = DriftReadingProgressRepository(database);
      final collectionRepository = DriftBookCollectionRepository(database);
      await progressRepository.save(
        ReadingProgress(
          publicationId: publication.id,
          locator: const TextOffsetLocator(chapterIndex: 1, offset: 10),
          updatedAt: DateTime(2026, 8, 27),
        ),
      );
      await collectionRepository.addPublication(
        SystemBookCollections.favorites,
        publication.id,
      );

      await publicationRepository.delete(publication.id);

      expect(await publicationRepository.findById(publication.id), isNull);
      expect(await progressRepository.load(publication.id), isNull);
      expect(
        await collectionRepository.listPublicationIds(
          SystemBookCollections.favorites,
        ),
        isEmpty,
      );
      expect(
        await database.select(database.storedPublicationAssets).get(),
        isEmpty,
      );
    },
  );

  test('persists publication date and tags', () async {
    final publication = Publication(
      id: 'metadata-book',
      source: LibrarySource(
        id: 'local-library',
        kind: LibrarySourceKind.local,
        name: 'Local library',
      ),
      title: 'Metadata book',
      format: PublicationFormat.epub,
      publishedAt: DateTime(2024, 5, 6),
      tags: const ['Fiction', 'Gardens'],
    );

    await publicationRepository.save(publication);

    final reloaded = await publicationRepository.findById(publication.id);
    expect(reloaded?.publishedAt, DateTime(2024, 5, 6));
    expect(reloaded?.tags, ['Fiction', 'Gardens']);
  });
}
