import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/data/import/desktop_publication_drop_importer.dart';
import 'package:fbooks/data/import/file_picker_document_folder_picker.dart';
import 'package:fbooks/data/import/file_shared_publication_identity.dart';
import 'package:fbooks/data/import/local_wifi_transfer.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:flutter_test/flutter_test.dart';

const loopback = WifiTransferAddress(address: '127.0.0.1', name: 'Test');

class _Repository extends Fake implements PublicationRepository {
  final books = <Publication>[];
  bool fail = false;
  @override
  Future<Publication?> findByAssetLocation(Uri uri) async =>
      books.where((b) => b.assets.any((a) => a.location == uri)).firstOrNull;
  @override
  Future<List<Publication>> listPublications() async => books;
  @override
  Future<void> save(Publication book) async {
    if (fail) throw StateError('Database unavailable');
    books.removeWhere((b) => b.id == book.id);
    books.add(book);
  }
}

class _Store implements ManagedAssetStore {
  _Store(this.root);
  final Directory root;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final file = File('${root.path}/$assetId-$fileName');
    await bytes.cast<List<int>>().pipe(file.openWrite());
    return file.uri;
  }

  @override
  Future<void> delete(Uri location) => File.fromUri(location).delete();
}

void main() {
  late Directory root;
  late LocalWifiTransfer transfer;
  late HttpClient client;
  late DateTime now;
  LocalWifiTransfer create({int maximum = wifiMaximumFileBytes}) =>
      LocalWifiTransfer(
        directory: () async => Directory('${root.path}/inbox'),
        maximumFileBytes: maximum,
        now: () => now,
      );
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-wifi-test-');
    now = DateTime(2026, 11, 17);
    client = HttpClient();
    transfer = create();
    await transfer.start(loopback);
  });
  tearDown(() async {
    client.close(force: true);
    await transfer.close();
    await root.delete(recursive: true);
  });
  Future<int> upload(
    String name,
    List<int> bytes, {
    String? code,
    String? origin,
    bool chunked = false,
  }) async {
    final request = await client.postUrl(
      transfer.state.url!.replace(
        path: '/upload',
        queryParameters: {'name': name},
      ),
    );
    request.headers.set('X-Fbooks-Code', code ?? transfer.state.code!);
    if (origin != null) request.headers.set('Origin', origin);
    if (!chunked) request.contentLength = bytes.length;
    request.add(bytes);
    final response = await request.close();
    await response.drain<void>();
    return response.statusCode;
  }

  test(
    'page is static, code protected, and successful bytes survive restart',
    () async {
      final response = await client
          .getUrl(transfer.state.url!)
          .then((r) => r.close());
      final page = await utf8.decodeStream(response);
      expect(response.statusCode, 200);
      expect(page, isNot(contains(transfer.state.code!)));
      expect(
        response.headers.value('content-security-policy'),
        contains("frame-ancestors 'none'"),
      );
      expect(await upload('book.txt', utf8.encode('Hello book.')), 202);
      final pending = await transfer.takePending();
      expect(pending, hasLength(1));
      expect(pending.single.openAfterImport, isFalse);
      expect(
        await File.fromUri(pending.single.locations.single).readAsString(),
        'Hello book.',
      );
      expect(await transfer.takePending(), isEmpty);
      await transfer.close();
      transfer = create();
      final restored = await transfer.takePending();
      expect(restored.single.id, pending.single.id);
      await transfer.finish(restored.single.id);
      expect(await transfer.takePending(), isEmpty);
      expect(await Directory('${root.path}/inbox').list().toList(), isEmpty);
    },
  );

  test(
    'bad code, foreign origins, unsupported folders and traversal are rejected',
    () async {
      expect(await upload('book.txt', [1], code: 'wrong'), 401);
      expect(
        await upload('book.txt', [1], origin: 'https://external.example'),
        403,
      );
      for (final name in [
        '../book.txt',
        'folder\\book.txt',
        'book.txt\n',
        'book.txt.',
        'book.html',
        'book.md',
        'book.cbr',
        'book.zip',
      ]) {
        expect(await upload(name, [1]), 415, reason: name);
      }
      expect(await transfer.takePending(), isEmpty);
      expect(await Directory('${root.path}/inbox').list().toList(), isEmpty);
    },
  );

  test('code attempts are bounded and the next window allows retry', () async {
    for (var i = 0; i < 10; i++) {
      expect(await upload('book.txt', [1], code: 'wrong'), 401);
    }
    expect(await upload('book.txt', [1]), 429);
    now = now.add(const Duration(minutes: 1));
    expect(await upload('book.txt', [1]), 202);
  });

  test(
    'sequential browser uploads can immediately queue the next file',
    () async {
      for (var i = 0; i < 5; i++) {
        expect(await upload('book-$i.txt', utf8.encode('Book $i')), 202);
      }
      expect(await transfer.takePending(), hasLength(5));
      expect(transfer.state.fileName, isNull);
    },
  );

  test('known and chunked oversize requests clean staged bytes', () async {
    await transfer.close();
    transfer = create(maximum: 8);
    await transfer.start(loopback);
    expect(await upload('book.txt', List.filled(9, 1)), 413);
    expect(await upload('book.txt', List.filled(9, 1), chunked: true), 413);
    expect(await transfer.takePending(), isEmpty);
    expect(await Directory('${root.path}/inbox').list().toList(), isEmpty);
  });

  test('oversized headers respond before the client sends the body', () async {
    await transfer.close();
    transfer = create(maximum: 8);
    await transfer.start(loopback);
    final url = transfer.state.url!;
    final socket = await Socket.connect(url.host, url.port);
    addTearDown(socket.destroy);
    final response = utf8.decodeStream(socket);
    socket.write(
      'POST /upload?name=oversized.txt HTTP/1.1\r\n'
      'Host: ${url.authority}\r\n'
      'X-Fbooks-Code: ${transfer.state.code}\r\n'
      'Content-Length: 9\r\n\r\n',
    );
    await socket.flush();
    final reply = await response.timeout(const Duration(seconds: 5));
    expect(reply, startsWith('HTTP/1.1 413 '));
    expect(reply, contains('{"error":"size"}'));
    expect(await transfer.takePending(), isEmpty);
    expect(await Directory('${root.path}/inbox').list().toList(), isEmpty);
    expect(await upload('after-rejection.txt', [1]), 202);
  });

  test(
    'empty files retain the existing importer empty-content behavior',
    () async {
      expect(await upload('empty.txt', []), 202);
      final request = (await transfer.takePending()).single;
      expect(await File.fromUri(request.locations.single).length(), 0);
      await transfer.finish(request.id);
      expect(await transfer.takePending(), isEmpty);
    },
  );

  test(
    'stopping an active upload cleans its partial file and closes the server',
    () async {
      final receiving = transfer.states.firstWhere((s) => s.fileName != null);
      final request = await client.postUrl(
        transfer.state.url!.replace(
          path: '/upload',
          queryParameters: {'name': 'slow.txt'},
        ),
      );
      request.contentLength = 100;
      request.headers.set('X-Fbooks-Code', transfer.state.code!);
      request.add([1, 2]);
      await request.flush();
      await receiving;
      expect(await upload('busy.txt', [1]), 409);
      await transfer.stop();
      request.abort();
      await request.done
          .catchError((Object error) => throw error)
          .then<void>((_) {}, onError: (Object _) {});
      expect(transfer.state.running, isFalse);
      expect(await transfer.takePending(), isEmpty);
      expect(await Directory('${root.path}/inbox').list().toList(), isEmpty);
      await transfer.start(loopback);
      expect(await upload('retry.txt', [1]), 202);
    },
  );

  test(
    'client disconnect discards incomplete bytes and releases the upload slot',
    () async {
      final url = transfer.state.url!;
      final socket = await Socket.connect(url.host, url.port);
      addTearDown(socket.destroy);
      final received = transfer.states.firstWhere(
        (s) => s.fileName == 'interrupted.txt' && s.receivedBytes >= 65536,
      );
      socket.write(
        'POST /upload?name=interrupted.txt HTTP/1.1\r\n'
        'Host: ${url.authority}\r\n'
        'X-Fbooks-Code: ${transfer.state.code}\r\n'
        'Content-Length: 131072\r\n\r\n',
      );
      socket.add(Uint8List(65536));
      await socket.flush();
      await received;
      final cleaned = transfer.states.firstWhere(
        (s) => s.fileName == null && s.error != null,
      );
      socket.destroy();
      await cleaned;

      expect(transfer.state.running, isTrue);
      expect(await transfer.takePending(), isEmpty);
      expect(await Directory('${root.path}/inbox').list().toList(), isEmpty);
      expect(await upload('after-disconnect.txt', utf8.encode('Intact.')), 202);
      final pending = (await transfer.takePending()).single;
      expect(
        await File.fromUri(pending.locations.single).readAsString(),
        'Intact.',
      );
      expect(transfer.state.error, isNull);
    },
  );

  test(
    'failed imports remain deferred across restart until explicit retry',
    () async {
      await upload('book.txt', [1, 2]);
      final request = (await transfer.takePending()).single;
      await transfer.finish(request.id, succeeded: false);
      expect(await transfer.takePending(), isEmpty);
      await transfer.close();
      transfer = create();
      expect(await transfer.takePending(), isEmpty);
      expect(transfer.state.pendingCount, 1);
      await transfer.retryPending();
      expect((await transfer.takePending()).single.id, request.id);
    },
  );

  test(
    'real importer retries database failure and deduplicates repeated content',
    () async {
      final repository = _Repository();
      final assets = await Directory('${root.path}/assets').create();
      final opener = OpenSystemPublications(
        DesktopPublicationDropImporter(
          LocalPublicationImporter(repository, _Store(assets)),
          FilePickerDocumentFolderPicker(),
        ),
        repository,
        sharedIdentity: const FileSharedPublicationIdentity(),
      );
      await upload('book.txt', utf8.encode('Repeatable text.'));
      final first = (await transfer.takePending()).single;
      repository.fail = true;
      await expectLater(opener.open(first), throwsStateError);
      await transfer.finish(first.id, succeeded: false);
      repository.fail = false;
      await transfer.retryPending();
      final retry = (await transfer.takePending()).single;
      final imported = (await opener.open(retry))!;
      expect(imported.summary.imported, hasLength(1));
      await transfer.finish(retry.id);
      await upload('renamed.txt', utf8.encode('Repeatable text.'));
      final duplicate = (await transfer.takePending()).single;
      expect((await opener.open(duplicate))!.summary.duplicates, hasLength(1));
      await transfer.finish(duplicate.id);
      expect(repository.books, hasLength(1));
      final managed = repository.books.single.assets.firstWhere(
        (a) => a.kind.isReadableLocalFile,
      );
      expect(
        await File.fromUri(managed.location).readAsString(),
        'Repeatable text.',
      );
    },
  );

  test(
    'storage write failure responds and allows repair before retry',
    () async {
      final inbox = Directory('${root.path}/inbox');
      await inbox.delete();
      final blocked = File(inbox.path);
      await blocked.writeAsString('blocked');
      expect(await upload('book.txt', [1, 2]), 500);
      expect(transfer.state.fileName, isNull);
      expect(await transfer.takePending(), isEmpty);
      await blocked.delete();
      await inbox.create();
      expect(await upload('book.txt', [1, 2]), 202);
    },
  );

  test('failed start leaves a stopped service and can be retried', () async {
    await expectLater(
      transfer.start(
        const WifiTransferAddress(address: '0.0.0.0', name: 'Invalid'),
      ),
      throwsArgumentError,
    );
    expect(transfer.state.running, isFalse);
    expect(transfer.state.code, isNull);
    expect(transfer.state.error, isNotNull);
    await transfer.start(loopback);
    expect(await upload('recovered.txt', [1]), 202);
  });

  test('valid long file names retain their original name', () async {
    final name = '${'a' * 200}.txt';
    expect(await upload(name, [1, 2]), 202);
    final request = (await transfer.takePending()).single;
    expect(request.locations.single.pathSegments.last, name);
  });

  test('startup removes incomplete and completed cleanup journals', () async {
    await transfer.close();
    final partial = await Directory('${root.path}/inbox/.partial-interrupted')
        .create();
    await File('${partial.path}/book.txt').writeAsString('partial');
    await Directory('${root.path}/inbox/.finished-old').create();
    transfer = create();
    expect(await transfer.takePending(), isEmpty);
    expect(await Directory('${root.path}/inbox').list().toList(), isEmpty);
  });

  test(
    'an unavailable queue directory can be repaired and initialized again',
    () async {
      await transfer.close();
      final blocked = File('${root.path}/blocked');
      await blocked.writeAsString('blocked');
      transfer = LocalWifiTransfer(
        directory: () async => Directory(blocked.path),
      );
      await expectLater(
        transfer.takePending(),
        throwsA(isA<FileSystemException>()),
      );
      await blocked.delete();
      await transfer.start(loopback);
      expect(await upload('recovered.txt', [1, 2]), 202);
      expect(await transfer.takePending(), hasLength(1));
    },
  );
}
