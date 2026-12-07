import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_import_coordinator.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';
import 'package:fbooks/application/transfers/wifi_import_worker.dart';
import 'package:fbooks/data/import/desktop_publication_drop_importer.dart';
import 'package:fbooks/data/import/file_picker_document_folder_picker.dart';
import 'package:fbooks/data/import/file_shared_publication_identity.dart';
import 'package:fbooks/data/import/local_wifi_transfer.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends Fake implements PublicationRepository {
  final books = <Publication>[];
  bool fail = false;
  Completer<void>? hold;
  final saving = Completer<void>();
  @override
  Future<Publication?> findByAssetLocation(Uri uri) async =>
      books.where((b) => b.assets.any((a) => a.location == uri)).firstOrNull;
  @override
  Future<List<Publication>> listPublications() async => books;
  @override
  Future<void> save(Publication book) async {
    if (!saving.isCompleted) saving.complete();
    await hold?.future;
    if (fail) throw StateError('Database unavailable');
    books.removeWhere((b) => b.id == book.id);
    books.add(book);
  }
}

class _Store implements ManagedAssetStore {
  _Store(this.directory);
  final Directory directory;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final file = File('${directory.path}/$assetId-$fileName');
    await bytes.cast<List<int>>().pipe(file.openWrite());
    return file.uri;
  }

  @override
  Future<void> delete(Uri location) => File.fromUri(location).delete();
}

void main() {
  late Directory root;
  late TransferTasks tasks;
  late LocalWifiTransfer transfer;
  late WifiImportWorker worker;
  late _Repository repository;
  late HttpClient client;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-wifi-batch-');
    tasks = TransferTasks();
    repository = _Repository();
    client = HttpClient();
    transfer = LocalWifiTransfer(
      tasks: tasks,
      directory: () async => Directory('${root.path}/inbox'),
    );
    final assets = await Directory('${root.path}/assets').create();
    worker = WifiImportWorker(
      transfer: transfer,
      tasks: tasks,
      coordinator: PublicationImportCoordinator(),
      opener: OpenSystemPublications(
        DesktopPublicationDropImporter(
          LocalPublicationImporter(repository, _Store(assets)),
          FilePickerDocumentFolderPicker(),
        ),
        repository,
        sharedIdentity: const FileSharedPublicationIdentity(),
      ),
    );
    await transfer.start(
      const WifiTransferAddress(address: '127.0.0.1', name: 'Test'),
    );
    worker.start();
  });
  tearDown(() async {
    repository.hold?.complete();
    await worker.close();
    client.close(force: true);
    await transfer.close();
    await tasks.close();
    await root.delete(recursive: true);
  });
  Future<(int, Map<String, dynamic>)> api(
    String path, {
    Object? body,
    String? code,
  }) async {
    final request = await client.openUrl(
      body == null ? 'GET' : 'POST',
      transfer.state.url!.resolve(path),
    );
    request.headers.set('X-Fbooks-Code', code ?? transfer.state.code!);
    if (body != null) request.write(jsonEncode(body));
    final response = await request.close();
    return (
      response.statusCode,
      jsonDecode(await utf8.decodeStream(response)) as Map<String, dynamic>,
    );
  }

  Future<List<String>> register() async {
    final (status, result) = await api(
      '/batch',
      body: {
        'files': [
          {'name': 'first.txt', 'size': 4},
          {'name': 'second.txt', 'size': 4},
        ],
      },
    );
    expect(status, 201);
    return (result['ids'] as List).cast<String>();
  }

  Future<int> upload(String id, String name) async {
    final request = await client.postUrl(
      transfer.state.url!.replace(
        path: '/upload',
        queryParameters: {'task': id, 'name': name},
      ),
    );
    request.headers.set('X-Fbooks-Code', transfer.state.code!);
    request.contentLength = 4;
    request.add(utf8.encode('Book'));
    final response = await request.close();
    await response.drain<void>();
    return response.statusCode;
  }

  Future<void> stage(String id, TransferStage value) async {
    if (tasks[id]?.stage == value) return;
    await tasks.changes.firstWhere((_) => tasks[id]?.stage == value);
  }

  test(
    'manifest is authenticated and validated atomically before creating rows',
    () async {
      expect((await api('/tasks', code: 'incorrect')).$1, 401);
      expect(
        (await api(
          '/batch',
          body: {
            'files': [
              {'name': 'valid.txt', 'size': 4},
              {'name': '../bad.txt', 'size': 4},
            ],
          },
        )).$1,
        400,
      );
      expect(tasks.tasks, isEmpty);
      final ids = await register();
      final (_, snapshot) = await api('/tasks');
      expect((snapshot['tasks'] as List).map((t) => t['stage']), [
        'waiting',
        'waiting',
      ]);
      expect(ids, hasLength(2));
    },
  );

  test('receipt imports automatically and the next registered file waits for commit', () async {
    repository.hold = Completer<void>();
    final ids = await register();
    expect(await upload(ids[0], 'first.txt'), 202);
    await repository.saving.future;
    expect(tasks[ids[0]]!.stage, TransferStage.importing);
    expect(await upload(ids[1], 'second.txt'), 409);
    repository.hold!.complete();
    repository.hold = null;
    await stage(ids[0], TransferStage.completed);
    expect(await upload(ids[1], 'second.txt'), 202);
    await stage(ids[1], TransferStage.duplicate);
    expect(repository.books, hasLength(1));
    expect(transfer.state.running, isTrue);
    expect(transfer.state.pendingCount, 0);
    final (_, result) = await api('/tasks');
    expect((result['tasks'] as List).map((t) => t['stage']), [
      'completed',
      'duplicate',
    ]);
  });

  test(
    'failed imports retain bytes and retry the same task without reuploading',
    () async {
      repository.fail = true;
      final ids = await register();
      expect(await upload(ids[0], 'first.txt'), 202);
      await stage(ids[0], TransferStage.failed);
      expect(transfer.state.pendingCount, 1);
      final inbox = Directory('${root.path}/inbox');
      expect(await inbox.list().length, 1);
      repository.fail = false;
      expect((await api('/retry?id=${ids[0]}', body: {})).$1, 200);
      await stage(ids[0], TransferStage.completed);
      expect(transfer.state.pendingCount, 0);
      expect(tasks.tasks, hasLength(2));
    },
  );

  test(
    'skip removes only a failed file and cancel preserves committed tasks',
    () async {
      repository.fail = true;
      final ids = await register();
      expect(await upload(ids[0], 'first.txt'), 202);
      await stage(ids[0], TransferStage.failed);
      expect((await api('/skip?id=${ids[0]}', body: {})).$1, 200);
      expect(tasks[ids[0]]!.stage, TransferStage.skipped);
      expect(transfer.state.pendingCount, 0);
      expect((await api('/cancel', body: {})).$1, 200);
      expect(tasks[ids[1]]!.stage, TransferStage.cancelled);
      expect(await Directory('${root.path}/inbox').list().length, 0);
    },
  );
  test(
    'a lost registration response can be retried without duplicating the batch',
    () async {
      final body = {
        'clientId': 'same-browser-request',
        'files': [
          {'name': 'first.txt', 'size': 4},
        ],
      };
      final first = await api('/batch', body: body);
      final retry = await api('/batch', body: body);
      expect(first.$1, 201);
      expect(retry.$1, first.$1);
      expect(retry.$2, first.$2);
      expect(tasks.tasks, hasLength(1));
      expect(
        (await api(
          '/batch',
          body: {
            'clientId': 'same-browser-request',
            'files': [
              {'name': 'changed.txt', 'size': 4},
            ],
          },
        )).$1,
        400,
      );
    },
  );

  test(
    'the manifest order prevents skipping an unresolved preceding book',
    () async {
      final ids = await register();
      expect(await upload(ids[1], 'second.txt'), 409);
      expect(repository.books, isEmpty);
      expect(tasks[ids[1]]!.stage, TransferStage.waiting);
    },
  );
  test('a restored inbox rebuilds its task and imports without reopening reception', () async {
    await worker.close();
    final ids = await register();
    expect(await upload(ids[0], 'first.txt'), 202);
    await transfer.close();
    await tasks.close();
    tasks = TransferTasks();
    transfer = LocalWifiTransfer(
      tasks: tasks,
      directory: () async => Directory('${root.path}/inbox'),
    );
    final assets = Directory('${root.path}/assets');
    worker = WifiImportWorker(
      transfer: transfer,
      tasks: tasks,
      coordinator: PublicationImportCoordinator(),
      opener: OpenSystemPublications(
        DesktopPublicationDropImporter(
          LocalPublicationImporter(repository, _Store(assets)),
          FilePickerDocumentFolderPicker(),
        ),
        repository,
        sharedIdentity: const FileSharedPublicationIdentity(),
      ),
    );
    worker.start();
    await stage(ids[0], TransferStage.completed);
    expect(repository.books, hasLength(1));
    expect(transfer.state.running, isFalse);
    expect(transfer.state.pendingCount, 0);
    expect(tasks.tasks, hasLength(1));
  });
}
