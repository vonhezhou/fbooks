import 'dart:typed_data';

import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';
import 'package:fbooks/application/library/shared_publication_identity.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _SharedIdentity implements SharedPublicationIdentity {
  @override
  Future<Uri?> identify(Uri location) async =>
      Uri.parse('fbooks-shared://sha256/epub/repaired');
}

void main() {
  group('LocalPublicationRepairer', () {
    for (final rehash in [false, true]) {
      test(
        'repaired shared books replace stale content identity rehash=$rehash',
        () async {
          final book = _localEpub();
          final stale = Uri.parse('fbooks-shared://sha256/epub/original');
          final origin = Uri.parse('fbooks-url-account://sha256/account');
          final original = Publication(
            id: book.id,
            source: book.source,
            title: book.title,
            format: book.format,
            assets: [
              ...book.assets,
              PublicationAsset(
                id: 'url-origin',
                publicationId: book.id,
                kind: PublicationAssetKind.importedSource,
                location: origin,
              ),
              PublicationAsset(
                id: 'shared-content-${book.id}',
                publicationId: book.id,
                kind: PublicationAssetKind.importedSource,
                location: stale,
              ),
            ],
          );
          final repository = _MemoryPublicationRepository([original]);
          final repairer = LocalPublicationRepairer(
            repository,
            _FakeManagedAssetStore(),
            comicArchiveFileNameEncodingRepository: _EncodingRepository(),
            sharedIdentity: rehash ? _SharedIdentity() : null,
          );
          final repaired = await repairer.repair(
            publicationId: book.id,
            replacement: LocalPublicationCandidate(
              fileName: 'Replacement.epub',
              location: Uri.file('/replacement/Replacement.epub'),
            ),
          );
          expect(
            repaired.assets.any((asset) => asset.location == stale),
            false,
          );
          expect(
            repaired.assets
                .where((asset) => asset.location.scheme == 'fbooks-shared')
                .map((asset) => asset.location.toString()),
            rehash ? ['fbooks-shared://sha256/epub/repaired'] : isEmpty,
          );
          expect((await repository.findById(book.id))!.id, book.id);
          expect(
            repaired.assets.any((asset) => asset.location == origin),
            true,
          );
        },
      );
    }

    test(
      'repoints a local publication without changing its metadata',
      () async {
        final original = Publication(
          id: 'book-1',
          source: const LibrarySource(
            id: 'local-library',
            kind: LibrarySourceKind.local,
            name: 'Local library',
          ),
          title: 'A local book',
          authors: const ['Ada'],
          description: 'Metadata remains intact.',
          format: PublicationFormat.epub,
          assets: [
            PublicationAsset(
              id: 'book-1-file',
              publicationId: 'book-1',
              kind: PublicationAssetKind.localFile,
              location: Uri.file('/missing/book.epub'),
              mediaType: 'application/epub+zip',
            ),
          ],
        );
        final repository = _MemoryPublicationRepository([original]);
        final encodingRepository = _EncodingRepository();
        final repairer = LocalPublicationRepairer(
          repository,
          _FakeManagedAssetStore(),
          comicArchiveFileNameEncodingRepository: encodingRepository,
        );

        final repaired = await repairer.repair(
          publicationId: original.id,
          replacement: LocalPublicationCandidate(
            fileName: 'Replacement.epub',
            location: Uri.file('/replacement/Replacement.epub'),
          ),
        );

        expect(repaired.id, original.id);
        expect(repaired.title, original.title);
        expect(repaired.authors, original.authors);
        expect(repaired.description, original.description);
        expect(
          repaired.assets
              .singleWhere(
                (asset) => asset.kind == PublicationAssetKind.importedSource,
              )
              .location,
          Uri.file('/replacement/Replacement.epub'),
        );
        expect(
          (await repository.findById(original.id))?.assets
              .singleWhere(
                (asset) => asset.kind == PublicationAssetKind.managedFile,
              )
              .location
              .path,
          startsWith('/managed/'),
        );
        expect(encodingRepository.deletedPublicationIds, [original.id]);
      },
    );

    test('rejects a replacement with a different format', () async {
      final repository = _MemoryPublicationRepository([_localEpub()]);
      final repairer = LocalPublicationRepairer(
        repository,
        _FakeManagedAssetStore(),
        comicArchiveFileNameEncodingRepository: _EncodingRepository(),
      );

      expect(
        () => repairer.repair(
          publicationId: 'book-1',
          replacement: LocalPublicationCandidate(
            fileName: 'Other.cbz',
            location: Uri.file('/replacement/Other.cbz'),
          ),
        ),
        throwsArgumentError,
      );
    });

    test(
      'rejects a replacement already assigned to another publication',
      () async {
        final original = _localEpub();
        final alreadyImported = Publication(
          id: 'book-2',
          source: original.source,
          title: 'Another book',
          format: PublicationFormat.epub,
          assets: [
            PublicationAsset(
              id: 'book-2-file',
              publicationId: 'book-2',
              kind: PublicationAssetKind.localFile,
              location: Uri.file('/replacement/Shared.epub'),
            ),
          ],
        );
        final repository = _MemoryPublicationRepository([
          original,
          alreadyImported,
        ]);
        final repairer = LocalPublicationRepairer(
          repository,
          _FakeManagedAssetStore(),
          comicArchiveFileNameEncodingRepository: _EncodingRepository(),
        );

        expect(
          () => repairer.repair(
            publicationId: original.id,
            replacement: LocalPublicationCandidate(
              fileName: 'Shared.epub',
              location: Uri.file('/replacement/Shared.epub'),
            ),
          ),
          throwsStateError,
        );
      },
    );

    test(
      'replaces a CBZ generated cover and cleans up the previous one',
      () async {
        final publication = Publication(
          id: 'comic-1',
          source: const LibrarySource(
            id: 'local-library',
            kind: LibrarySourceKind.local,
            name: 'Local library',
          ),
          title: 'A comic',
          format: PublicationFormat.comicArchive,
          coverUri: Uri.file('/managed/old-cover.jpg'),
          assets: [
            PublicationAsset(
              id: 'source-file',
              publicationId: 'comic-1',
              kind: PublicationAssetKind.importedSource,
              location: Uri.file('/original/comic.cbz'),
            ),
            PublicationAsset(
              id: 'managed-file',
              publicationId: 'comic-1',
              kind: PublicationAssetKind.managedFile,
              location: Uri.file('/managed/old-comic.cbz'),
            ),
            PublicationAsset(
              id: 'cover-file',
              publicationId: 'comic-1',
              kind: PublicationAssetKind.coverImage,
              location: Uri.file('/managed/old-cover.jpg'),
            ),
          ],
        );
        final repository = _MemoryPublicationRepository([publication]);
        final store = _RecordingManagedAssetStore();
        final repairer = LocalPublicationRepairer(
          repository,
          store,
          comicArchiveFileNameEncodingRepository: _EncodingRepository(),
          publicationFormatInspector: _ComicPublicationInspector(),
          publicationCoverStore: PublicationCoverStore(store),
        );

        final repaired = await repairer.repair(
          publicationId: publication.id,
          replacement: LocalPublicationCandidate(
            fileName: 'Replacement.cbz',
            location: Uri.file('/replacement/Replacement.cbz'),
          ),
        );

        expect(repaired.coverUri, isNull);
        expect(
          repaired.assets.where(
            (asset) => asset.kind == PublicationAssetKind.coverImage,
          ),
          hasLength(1),
        );
        expect(
          store.deletedLocations,
          containsAll([
            Uri.file('/managed/old-comic.cbz'),
            Uri.file('/managed/old-cover.jpg'),
          ]),
        );
      },
    );
  });
}

Publication _localEpub() => Publication(
  id: 'book-1',
  source: const LibrarySource(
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
      location: Uri.file('/missing/book.epub'),
    ),
  ],
);

class _MemoryPublicationRepository implements PublicationRepository {
  _MemoryPublicationRepository(List<Publication> publications)
    : _publications = {
        for (final publication in publications) publication.id: publication,
      };

  final Map<PublicationId, Publication> _publications;

  @override
  Future<void> delete(PublicationId id) async {
    _publications.remove(id);
  }

  @override
  Future<Publication?> findByAssetLocation(Uri location) async {
    for (final publication in _publications.values) {
      if (publication.assets.any((asset) => asset.location == location)) {
        return publication;
      }
    }
    return null;
  }

  @override
  Future<Publication?> findById(PublicationId id) async => _publications[id];

  @override
  Future<List<Publication>> listPublications() async =>
      _publications.values.toList();

  @override
  Future<void> save(Publication publication) async {
    _publications[publication.id] = publication;
  }

  @override
  Stream<List<Publication>> watchPublications() =>
      Stream.value(_publications.values.toList());
}

class _FakeManagedAssetStore implements ManagedAssetStore {
  @override
  Future<void> delete(Uri location) async {}

  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async => Uri.file('/managed/$assetId.$fileName');
}

class _RecordingManagedAssetStore extends _FakeManagedAssetStore {
  final deletedLocations = <Uri>[];

  @override
  Future<void> delete(Uri location) async {
    deletedLocations.add(location);
  }
}

class _ComicPublicationInspector implements PublicationFormatInspector {
  @override
  bool supports(PublicationFormat format) =>
      format == PublicationFormat.comicArchive;

  @override
  Future<PublicationInspection?> inspect({
    required PublicationFormat format,
    required Uri location,
  }) async => PublicationInspection(
    cover: CoverPayload(
      fileName: 'cover.png',
      bytes: Uint8List.fromList([1, 2, 3]),
      mediaType: 'image/png',
    ),
  );
}

class _EncodingRepository implements ComicArchiveFileNameEncodingRepository {
  final deletedPublicationIds = <PublicationId>[];

  @override
  Future<void> delete(PublicationId publicationId) async {
    deletedPublicationIds.add(publicationId);
  }

  @override
  Future<String?> load(PublicationId publicationId) async => null;

  @override
  Future<void> save(PublicationId publicationId, String? encodingName) async {}
}
