import 'dart:async';

import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_import_coordinator.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/application/library/shared_publication_identity.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/opds_fakes.dart';

class _Repository extends FakePublicationRepository {
  bool failIdentity = false;
  @override
  Future<void> save(Publication publication) async {
    if (failIdentity &&
        publication.assets.any(
          (asset) => asset.location.scheme == 'fbooks-shared',
        )) {
      throw StateError('identity write failed');
    }
    items.removeWhere((book) => book.id == publication.id);
    await super.save(publication);
  }

  @override
  Future<Publication?> findByAssetLocation(Uri location) async => items
      .where((book) => book.assets.any((asset) => asset.location == location))
      .firstOrNull;
}

Publication _book(Uri location) => Publication(
  id: location.toString(),
  source: const LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Local',
  ),
  title: 'Book',
  format: PublicationFormat.text,
  assets: [
    PublicationAsset(
      id: 'asset',
      publicationId: location.toString(),
      kind: PublicationAssetKind.managedFile,
      location: location,
    ),
  ],
);

class _SharedIdentity implements SharedPublicationIdentity {
  @override
  Future<Uri?> identify(Uri location) async =>
      Uri.parse('fbooks-shared://sha256/text/same-content');
}

class _Importer implements LocalPublicationDropImporter {
  final received = <Uri>[];
  Future<LocalPublicationImportResult?> Function(Uri)? action;
  @override
  Future<LocalPublicationImportResult?> import(
    List<LocalPublicationDrop> drops,
  ) async {
    received.add(drops.single.location);
    return action?.call(drops.single.location) ??
        LocalPublicationImportResult(
          imported: [_book(drops.single.location)],
          duplicates: [],
          unsupported: [],
        );
  }
}

void main() {
  late _Repository repository;
  late _Importer importer;
  late OpenSystemPublications open;
  final first = Uri.file('/tmp/中文 book.txt');
  final second = Uri.file('/tmp/second.txt');
  setUp(() {
    repository = _Repository();
    importer = _Importer();
    open = OpenSystemPublications(importer, repository);
  });
  SystemFileOpenRequest request(List<Uri> files) =>
      SystemFileOpenRequest(id: 'request', locations: files);

  test(
    'repeated sharing with a different queued path resumes the same book',
    () async {
      open = OpenSystemPublications(
        importer,
        repository,
        sharedIdentity: _SharedIdentity(),
      );
      final firstResult = await open.open(
        SystemFileOpenRequest(
          id: 'share-one',
          locations: [first],
          persistent: true,
        ),
      );
      final repeated = await open.open(
        SystemFileOpenRequest(
          id: 'share-two',
          locations: [second],
          persistent: true,
        ),
      );
      expect(repeated!.publication!.id, firstResult!.publication!.id);
      expect(repeated.summary.duplicates.length, 1);
      expect(importer.received, [first]);
      expect(
        repository.items.single.assets
            .where((asset) => asset.location.scheme == 'fbooks-shared')
            .length,
        1,
      );
    },
  );

  test('identity write failure retains the imported book and retry avoids another copy', () async {
    importer.action = (location) async {
      final book = _book(location);
      await repository.save(book);
      return LocalPublicationImportResult(
        imported: [book],
        duplicates: [],
        unsupported: [],
      );
    };
    open = OpenSystemPublications(
      importer,
      repository,
      sharedIdentity: _SharedIdentity(),
    );
    final shared = SystemFileOpenRequest(
      id: 'share-one',
      locations: [first],
      persistent: true,
    );
    repository.failIdentity = true;
    await expectLater(open.open(shared), throwsStateError);
    expect(repository.items.length, 1);
    repository.failIdentity = false;
    final retried = await open.open(shared);
    expect(retried!.publication!.id, first.toString());
    expect(retried.summary.duplicates.length, 1);
    expect(importer.received, [first]);
    expect(
      repository.items.single.assets.any(
        (asset) => asset.location.scheme == 'fbooks-shared',
      ),
      true,
    );
  });

  test('an exact file association keeps its book when another book has the same content identity', () async {
    final identity = Uri.parse('fbooks-shared://sha256/text/same-content');
    final exact = _book(first);
    repository.items.addAll([
      Publication(
        id: 'other-book',
        source: exact.source,
        title: 'Other',
        format: exact.format,
        assets: [
          PublicationAsset(
            id: 'other-identity',
            publicationId: 'other-book',
            kind: PublicationAssetKind.importedSource,
            location: identity,
          ),
        ],
      ),
      exact,
    ]);
    open = OpenSystemPublications(
      importer,
      repository,
      sharedIdentity: _SharedIdentity(),
    );
    final result = await open.open(
      SystemFileOpenRequest(id: 'exact', locations: [first], persistent: true),
    );
    expect(result!.publication!.id, exact.id);
    expect(importer.received, isEmpty);
  });

  test(
    'shared content lookup prefers local books over matching catalog metadata',
    () async {
      final identity = Uri.parse('fbooks-shared://sha256/text/same-content');
      final local = _book(first);
      repository.items.addAll([
        Publication(
          id: 'catalog-book',
          source: const LibrarySource(
            id: 'catalog',
            kind: LibrarySourceKind.opds,
            name: 'Catalog',
          ),
          title: 'Catalog',
          format: PublicationFormat.text,
          assets: [
            PublicationAsset(
              id: 'catalog-identity',
              publicationId: 'catalog-book',
              kind: PublicationAssetKind.importedSource,
              location: identity,
            ),
          ],
        ),
        Publication(
          id: 'local-book',
          source: local.source,
          title: 'Local',
          format: local.format,
          assets: [
            PublicationAsset(
              id: 'local-identity',
              publicationId: 'local-book',
              kind: PublicationAssetKind.importedSource,
              location: identity,
            ),
          ],
        ),
      ]);
      open = OpenSystemPublications(
        importer,
        repository,
        sharedIdentity: _SharedIdentity(),
      );
      final result = await open.open(
        SystemFileOpenRequest(
          id: 'new-path',
          locations: [second],
          persistent: true,
        ),
      );
      expect(result!.publication!.id, 'local-book');
      expect(importer.received, isEmpty);
    },
  );

  test(
    'a cover image location does not resume its owning publication',
    () async {
      final cover = Uri.file('/tmp/cover.png');
      repository.items.add(
        Publication(
          id: 'cover-owner',
          title: 'Cover owner',
          format: PublicationFormat.text,
          source: _book(first).source,
          assets: [
            PublicationAsset(
              id: 'cover',
              publicationId: 'cover-owner',
              kind: PublicationAssetKind.coverImage,
              location: cover,
            ),
          ],
        ),
      );
      importer.action = (uri) async => LocalPublicationImportResult(
        imported: [],
        duplicates: [],
        unsupported: [
          LocalPublicationCandidate(fileName: 'cover.png', location: uri),
        ],
      );
      final result = await open.open(request([cover]));
      expect(result!.publication, isNull);
      expect(result.summary.unsupported, hasLength(1));
      expect(importer.received, [cover]);
    },
  );

  test('single new file opens its imported publication and multiple files remain in the library', () async {
    expect(
      (await open.open(request([first])))!.publication!.id,
      first.toString(),
    );
    final batch = await open.open(request([first, second]));
    expect(batch!.publication, isNull);
    expect(batch.summary.imported, hasLength(2));
  });

  test(
    'an existing document resumes without invoking a resource directory picker',
    () async {
      repository.items.add(_book(first));
      final result = await open.open(request([first]));
      expect(result!.publication, same(repository.items.single));
      expect(result.summary.duplicates.single.location, first);
      expect(importer.received, isEmpty);
      expect((await open.open(request([first, first])))!.publication, isNull);
    },
  );

  test('cancellation, unsupported content and a partial batch never auto-open another file', () async {
    importer.action = (uri) async => uri == first
        ? null
        : LocalPublicationImportResult(
            imported: [_book(uri)],
            duplicates: [],
            unsupported: [],
          );
    expect(await open.open(request([first])), isNull);
    final partial = await open.open(request([first, second]));
    expect(partial!.summary.imported, hasLength(1));
    expect(partial.publication, isNull);
    importer.action = (uri) async => LocalPublicationImportResult(
      imported: [],
      duplicates: [],
      unsupported: [
        LocalPublicationCandidate(fileName: 'unsupported', location: uri),
      ],
    );
    final unsupported = await open.open(request([first]));
    expect(unsupported!.publication, isNull);
    expect(unsupported.summary.unsupported, hasLength(1));
  });

  test('a selected directory entry duplicate resolves to its actual existing publication', () async {
    repository.items.add(_book(second));
    importer.action = (_) async => LocalPublicationImportResult(
      imported: [],
      duplicates: [
        LocalPublicationCandidate(fileName: 'entry.md', location: second),
      ],
      unsupported: [],
    );
    expect(
      (await open.open(request([first])))!.publication,
      same(repository.items.single),
    );
    await expectLater(
      open.open(request([Uri.parse('https://example.org/book.txt')])),
      throwsFormatException,
    );
  });

  test(
    'copy failure can be retried without losing an earlier committed file',
    () async {
      importer.action = (uri) async {
        if (uri == second) throw StateError('copy failed');
        final book = _book(uri);
        repository.items.add(book);
        return LocalPublicationImportResult(
          imported: [book],
          duplicates: [],
          unsupported: [],
        );
      };
      await expectLater(open.open(request([first, second])), throwsStateError);
      importer.action = null;
      final result = await open.open(request([first, second]));
      expect(result!.summary.duplicates.single.location, first);
      expect(result.summary.imported.single.id, second.toString());
    },
  );

  test(
    'manual import and external opening serialize and recover after a failure',
    () async {
      final coordinator = PublicationImportCoordinator();
      final gate = Completer<void>();
      final started = Completer<void>();
      final events = <String>[];
      final manual = coordinator.run(() async {
        events.add('manual');
        started.complete();
        await gate.future;
        throw StateError('failure');
      });
      final expectation = expectLater(manual, throwsStateError);
      final external = coordinator.run(() async {
        events.add('external');
        return 42;
      });
      await started.future;
      expect(events, ['manual']);
      gate.complete();
      await expectation;
      expect(await external, 42);
      expect(events, ['manual', 'external']);
    },
  );
}
