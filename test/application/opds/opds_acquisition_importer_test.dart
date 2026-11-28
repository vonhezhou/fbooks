import 'dart:async';
import 'dart:typed_data';

import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/opds/opds_acquisition_importer.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_credentials_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fbooks/data/opds/http_remote_asset_fetcher.dart';
import 'package:http/http.dart' as http;
import 'package:fbooks/application/sources/opds_catalog_books.dart';

void main() {
  test(
    'OPDS browsing and download agree on supported publication media types',
    () async {
      for (final entry in {
        'audio/mpeg': PublicationFormat.audio,
        'audio/mp4': PublicationFormat.audio,
        'application/x-mobipocket-ebook': PublicationFormat.mobi,
        'application/vnd.amazon.mobi8-ebook; charset=binary':
            PublicationFormat.mobi,
        'application/x-fictionbook+xml': PublicationFormat.fb2,
        'text/markdown; charset=utf-8': PublicationFormat.markdown,
        'text/html': PublicationFormat.html,
        'application/fb2+zip': PublicationFormat.fb2,
      }.entries) {
        final acquisition = OpdsAcquisition(
          href: Uri.parse('https://books.example.org/download'),
          mediaType: entry.key,
        );
        expect(acquisitionFormat(acquisition), entry.value);
        final importer = OpdsAcquisitionImporter(
          _MemoryPublicationRepository(),
          _FakeRemoteAssetFetcher(),
          _FakeManagedAssetStore(),
          credentialsRepository: _FixedCredentialsRepository(),
        );
        final result = await importer.acquire(
          source: _source,
          publication: const OpdsPublication(
            title: 'MOBI',
            authors: [],
            acquisitions: [],
          ),
          acquisition: acquisition,
        );
        expect(result.format, entry.value);
      }
    },
  );
  test(
    'downloads an OPDS acquisition and retains remote and local assets',
    () async {
      final repository = _MemoryPublicationRepository();
      final fetcher = _FakeRemoteAssetFetcher();
      final store = _FakeManagedAssetStore();
      final credentials = _FixedCredentialsRepository();
      final importer = OpdsAcquisitionImporter(
        repository,
        fetcher,
        store,
        credentialsRepository: credentials,
      );
      final acquisition = OpdsAcquisition(
        href: Uri.parse('https://books.example.org/book.epub'),
        mediaType: 'application/epub+zip',
      );

      final progress = <OpdsDownloadProgress>[];
      final imported = await importer.acquire(
        source: _source,
        publication: OpdsPublication(
          title: 'Remote book',
          authors: ['Ada'],
          description: 'A downloaded classic.',
          coverUri: Uri.parse('https://books.example.org/covers/book.jpg'),
          acquisitions: [],
        ),
        acquisition: acquisition,
        onProgress: progress.add,
      );
      final duplicate = await importer.acquire(
        source: _source,
        publication: const OpdsPublication(
          title: 'Remote book, revised',
          authors: ['Ada', 'Grace'],
          description: 'Updated catalog metadata.',
          acquisitions: [],
        ),
        acquisition: acquisition,
      );

      expect(imported.assets, hasLength(2));
      expect(imported.assets.first.location, acquisition.href);
      expect(imported.assets.last.location.scheme, 'file');
      expect(imported.description, 'A downloaded classic.');
      expect(
        imported.coverUri,
        Uri.parse('https://books.example.org/covers/book.jpg'),
      );
      expect(store.savedBytes, [1, 2, 3]);
      expect(fetcher.fetchCount, 1);
      expect(fetcher.credentials, credentials.value);
      expect(progress.single.fraction, 1);
      expect(duplicate.id, imported.id);
      expect(duplicate.title, 'Remote book, revised');
      expect(duplicate.authors, ['Ada', 'Grace']);
      expect(duplicate.description, 'Updated catalog metadata.');
      expect(duplicate.assets, imported.assets);
    },
  );

  test('cancels an acquisition before it is persisted', () async {
    final repository = _MemoryPublicationRepository();
    final cancellation = OpdsDownloadCancellation()..cancel();
    final fetcher = _FakeRemoteAssetFetcher();
    final importer = OpdsAcquisitionImporter(
      repository,
      fetcher,
      _FakeManagedAssetStore(),
      credentialsRepository: _FixedCredentialsRepository(),
    );

    await expectLater(
      importer.acquire(
        source: _source,
        publication: const OpdsPublication(
          title: 'Remote book',
          authors: [],
          acquisitions: [],
        ),
        acquisition: OpdsAcquisition(
          href: Uri.parse('https://books.example.org/book.epub'),
          mediaType: 'application/epub+zip',
        ),
        cancellation: cancellation,
      ),
      throwsA(isA<OpdsDownloadCancelled>()),
    );
    expect(await repository.listPublications(), isEmpty);
    expect(fetcher.fetchCount, 0);
  });

  test('cancellation aborts pending response headers without closing shared client', () async {
    final repository = _MemoryPublicationRepository();
    final client = _AbortHeadersClient();
    final cancellation = OpdsDownloadCancellation();
    final importer = OpdsAcquisitionImporter(
      repository,
      HttpRemoteAssetFetcher(client),
      _FakeManagedAssetStore(),
      credentialsRepository: _FixedCredentialsRepository(),
    );
    final pending = importer.acquire(
      source: _source,
      publication: const OpdsPublication(
        title: 'Book',
        authors: [],
        acquisitions: [],
      ),
      acquisition: OpdsAcquisition(
        href: Uri.parse('https://books.example.org/book.epub'),
      ),
      cancellation: cancellation,
    );
    final check = expectLater(pending, throwsA(isA<OpdsDownloadCancelled>()));
    await client.started.future;
    cancellation.cancel();
    await check;
    expect(await repository.listPublications(), isEmpty);
    expect(client.closed, isFalse);
  });

  test(
    'cancellation during a stalled response body stays a domain cancellation',
    () async {
      final repository = _MemoryPublicationRepository();
      final client = _AbortBodyClient();
      final cancellation = OpdsDownloadCancellation();
      final importer = OpdsAcquisitionImporter(
        repository,
        HttpRemoteAssetFetcher(client),
        _FakeManagedAssetStore(),
        credentialsRepository: _FixedCredentialsRepository(),
      );
      final check = expectLater(
        importer.acquire(
          source: _source,
          publication: const OpdsPublication(
            title: 'Book',
            authors: [],
            acquisitions: [],
          ),
          acquisition: OpdsAcquisition(
            href: Uri.parse('https://books.example.org/book.epub'),
          ),
          cancellation: cancellation,
        ),
        throwsA(isA<OpdsDownloadCancelled>()),
      );
      await client.listening.future;
      cancellation.cancel();
      await check;
      expect(await repository.listPublications(), isEmpty);
    },
  );

  test(
    'cancellation before database commit removes a completed managed file',
    () async {
      final repository = _MemoryPublicationRepository();
      final cancellation = OpdsDownloadCancellation();
      final store = _CancelAfterSaveStore(cancellation);
      final importer = OpdsAcquisitionImporter(
        repository,
        _FakeRemoteAssetFetcher(),
        store,
        credentialsRepository: _FixedCredentialsRepository(),
      );
      await expectLater(
        importer.acquire(
          source: _source,
          publication: const OpdsPublication(
            title: 'Book',
            authors: [],
            acquisitions: [],
          ),
          acquisition: OpdsAcquisition(
            href: Uri.parse('https://books.example.org/book.epub'),
          ),
          cancellation: cancellation,
        ),
        throwsA(isA<OpdsDownloadCancelled>()),
      );
      expect(await repository.listPublications(), isEmpty);
      expect(store.deleted, store.completed);
    },
  );
}

class _AbortHeadersClient extends http.BaseClient {
  final started = Completer<void>();
  bool closed = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    started.complete();
    if (request is! http.Abortable) {
      throw StateError('Missing request cancellation');
    }
    await request.abortTrigger;
    throw http.RequestAbortedException(request.url);
  }

  @override
  void close() => closed = true;
}

class _AbortBodyClient extends http.BaseClient {
  final listening = Completer<void>();
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request is! http.Abortable) {
      listening.complete();
      throw StateError('Missing response cancellation');
    }
    final body = StreamController<List<int>>(
      onListen: () => listening.complete(),
    );
    request.abortTrigger!.then((_) {
      body.addError(http.RequestAbortedException(request.url));
      body.close();
    });
    return http.StreamedResponse(body.stream, 200);
  }
}

class _CancelAfterSaveStore extends _FakeManagedAssetStore {
  _CancelAfterSaveStore(this.cancellation);
  final OpdsDownloadCancellation cancellation;
  Uri? completed;
  Uri? deleted;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final location = await super.save(
      assetId: assetId,
      fileName: fileName,
      bytes: bytes,
    );
    completed = location;
    cancellation.cancel();
    return location;
  }

  @override
  Future<void> delete(Uri location) async => deleted = location;
}

final _source = LibrarySource(
  id: 'opds:https://books.example.org',
  kind: LibrarySourceKind.opds,
  name: 'books.example.org',
  endpoint: Uri(scheme: 'https', host: 'books.example.org'),
);

class _FakeRemoteAssetFetcher implements RemoteAssetFetcher {
  var fetchCount = 0;
  OpdsCredentials? credentials;

  @override
  Future<RemoteAssetResponse> fetch(
    Uri uri, {
    OpdsCredentials? credentials,
    Future<void>? abortTrigger,
  }) async {
    fetchCount++;
    this.credentials = credentials;
    return RemoteAssetResponse(
      bytes: Stream.value(Uint8List.fromList([1, 2, 3])),
      fileName: 'book.epub',
      mediaType: 'application/epub+zip',
      contentLength: 3,
    );
  }
}

class _FixedCredentialsRepository implements OpdsCredentialsRepository {
  final value = const OpdsCredentials(username: 'ada', password: 'secret');

  @override
  Future<void> delete(String sourceId) async {}

  @override
  Future<OpdsCredentials?> load(String sourceId) async => value;

  @override
  Future<void> save(String sourceId, OpdsCredentials credentials) async {}
}

class _FakeManagedAssetStore implements ManagedAssetStore {
  List<int> savedBytes = [];

  @override
  Future<void> delete(Uri location) async {}

  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    savedBytes = await bytes.expand((chunk) => chunk).toList();
    return Uri.file('/managed/$assetId.epub');
  }
}

class _MemoryPublicationRepository implements PublicationRepository {
  final Map<PublicationId, Publication> _publications = {};

  @override
  Future<void> delete(PublicationId id) async => _publications.remove(id);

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
  Stream<List<Publication>> watchPublications() async* {
    yield _publications.values.toList();
  }
}
