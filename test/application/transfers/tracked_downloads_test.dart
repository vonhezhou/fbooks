import 'dart:async';
import 'dart:typed_data';

import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/opds/opds_acquisition_importer.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_credentials_repository.dart';
import 'package:fbooks/application/transfers/tracked_downloads.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends Fake implements PublicationRepository {
  @override
  Future<Publication?> findByAssetLocation(Uri uri) async => null;
  @override
  Future<void> save(Publication publication) async {}
}

class _Credentials extends Fake implements OpdsCredentialsRepository {
  @override
  Future<OpdsCredentials?> load(String sourceId) async => null;
}

class _Store extends Fake implements ManagedAssetStore {
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    await bytes.drain<void>();
    return Uri.file('/managed/$assetId');
  }
}

class _Fetcher extends Fake implements RemoteAssetFetcher {
  int calls = 0;
  bool fail = true;
  Completer<void>? release;
  @override
  Future<RemoteAssetResponse> fetch(
    Uri uri, {
    OpdsCredentials? credentials,
    Future<void>? abortTrigger,
  }) async {
    calls++;
    await release?.future;
    if (fail) throw StateError('External network unavailable');
    return RemoteAssetResponse(
      bytes: Stream.value(Uint8List(4)),
      fileName: 'book.txt',
      contentLength: 4,
    );
  }
}

void main() {
  const source = LibrarySource(
    id: 'opds',
    kind: LibrarySourceKind.opds,
    name: 'Books',
  );
  final acquisition = OpdsAcquisition(
    href: Uri.parse('https://example.org/book.txt'),
  );
  const publication = OpdsPublication(
    title: 'Book',
    authors: [],
    acquisitions: [],
  );
  late TransferTasks tasks;
  late _Fetcher fetcher;
  late TrackedDownloads downloads;
  setUp(() {
    tasks = TransferTasks();
    fetcher = _Fetcher();
    final importer = OpdsAcquisitionImporter(
      _Repository(),
      fetcher,
      _Store(),
      credentialsRepository: _Credentials(),
    );
    downloads = TrackedDownloads(
      tasks: tasks,
      opdsImporter: () => importer,
      mansouImporter: () => throw UnimplementedError(),
      audioImporter: () => throw UnimplementedError(),
      urlImporter: () => throw UnimplementedError(),
    );
  });
  tearDown(() => tasks.close());

  test(
    'network failure retries the same row and completes with original importer',
    () async {
      await expectLater(
        downloads.opds(
          source: source,
          publication: publication,
          acquisition: acquisition,
        ),
        throwsStateError,
      );
      final id = tasks.tasks.single.id;
      expect(tasks[id]!.stage, TransferStage.failed);
      fetcher.fail = false;
      await tasks.retry(id);
      expect(fetcher.calls, 2);
      expect(tasks.tasks, hasLength(1));
      expect(tasks[id]!.stage, TransferStage.completed);
      expect(tasks[id]!.receivedBytes, 4);
    },
  );

  test('two callers share one active network transfer and one task', () async {
    fetcher.fail = false;
    fetcher.release = Completer<void>();
    final first = downloads.opds(
      source: source,
      publication: publication,
      acquisition: acquisition,
    );
    final second = downloads.opds(
      source: source,
      publication: publication,
      acquisition: acquisition,
    );
    await Future<void>.delayed(Duration.zero);
    expect(fetcher.calls, 1);
    expect(tasks.tasks, hasLength(1));
    fetcher.release!.complete();
    expect((await first).id, (await second).id);
  });

  test(
    'task cancellation reaches the original download cancellation boundary',
    () async {
      fetcher.fail = false;
      fetcher.release = Completer<void>();
      final result = downloads.opds(
        source: source,
        publication: publication,
        acquisition: acquisition,
      );
      final failure = expectLater(
        result,
        throwsA(isA<OpdsDownloadCancelled>()),
      );
      await Future<void>.delayed(Duration.zero);
      tasks.cancel(tasks.tasks.single.id);
      fetcher.release!.complete();
      await failure;
      expect(tasks.tasks.single.stage, TransferStage.cancelled);
    },
  );
}
