import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';
import 'package:fbooks/data/import/local_wifi_transfer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;
  late LocalWifiTransfer transfer;
  late HttpClient client;
  int? free;
  var reads = 0;
  var dropAfterPreflight = false;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fbooks-wifi-space-');
    client = HttpClient();
    free = 1024 * 1024 * 1024;
    reads = 0;
    dropAfterPreflight = false;
    transfer = LocalWifiTransfer(
      directory: () async => directory,
      storageReserveBytes: 2,
      availableBytes: (path) async {
        expect(path, directory.path);
        reads++;
        return dropAfterPreflight && reads > 1 ? 0 : free;
      },
    );
    await transfer.start(
      const WifiTransferAddress(address: '127.0.0.1', name: 'Test'),
    );
  });
  tearDown(() async {
    client.close(force: true);
    await transfer.close();
    await directory.delete(recursive: true);
  });
  Future<int> upload(List<int> bytes) async {
    final request = await client.postUrl(
      transfer.state.url!.replace(
        path: '/upload',
        queryParameters: {'name': 'book.txt'},
      ),
    );
    request.headers.set('X-Fbooks-Code', transfer.state.code!);
    request.contentLength = bytes.length;
    request.add(bytes);
    final response = await request.close();
    await response.drain<void>();
    return response.statusCode;
  }

  test('preflight reserves both receipt and import copy, rather than a queue quota', () async {
    free = 9; // 四字节接收 + 四字节副本 + 两字节安全余量，需要十字节。
    expect(await upload([1, 2, 3, 4]), 507);
    expect(transfer.tasks.tasks.single.error, 'space');
    expect(await directory.list().toList(), isEmpty);
    free = 10;
    expect(await upload([1, 2, 3, 4]), 202);
    expect(transfer.state.pendingCount, 1);
  });

  test(
    'unavailable capacity is rejected before an unsent request body',
    () async {
      free = null;
      final url = transfer.state.url!;
      final socket = await Socket.connect(url.host, url.port);
      addTearDown(socket.destroy);
      final response = utf8.decodeStream(socket);
      socket.write(
        'POST /upload?name=book.txt HTTP/1.1\r\nHost: ${url.authority}\r\n'
        'X-Fbooks-Code: ${transfer.state.code}\r\nContent-Length: 4\r\n\r\n',
      );
      await socket.flush();
      final reply = await response.timeout(const Duration(seconds: 5));
      expect(reply, startsWith('HTTP/1.1 503 '));
      expect(reply, contains('storage'));
      expect(await directory.list().toList(), isEmpty);
      expect(transfer.tasks.tasks.single.stage, TransferStage.failed);
    },
  );

  test(
    'a competing writer triggers a streaming check and partial cleanup',
    () async {
      dropAfterPreflight = true;
      expect(await upload(List.filled(9 * 1024 * 1024, 1)), 507);
      expect(reads, greaterThanOrEqualTo(2));
      expect(await directory.list().toList(), isEmpty);
      expect(transfer.state.pendingCount, 0);
      dropAfterPreflight = false;
      expect(await upload([1]), 202);
    },
  );

  test(
    'storage rejection finishes even if the sender withholds the tail',
    () async {
      dropAfterPreflight = true;
      final url = transfer.state.url!;
      final socket = await Socket.connect(url.host, url.port);
      addTearDown(socket.destroy);
      final reply = utf8.decodeStream(socket);
      const checkpoint = 8 * 1024 * 1024;
      socket.write(
        'POST /upload?name=book.txt HTTP/1.1\r\nHost: ${url.authority}\r\n'
        'X-Fbooks-Code: ${transfer.state.code}\r\n'
        'Content-Length: ${checkpoint + 1}\r\n\r\n',
      );
      socket.add(Uint8List(checkpoint));
      await socket.flush();
      final response = await reply.timeout(const Duration(seconds: 5));
      expect(response, startsWith('HTTP/1.1 507 '));
      expect(response, contains('space'));
      expect(await directory.list().toList(), isEmpty);
      dropAfterPreflight = false;
      expect(await upload([1]), 202);
    },
  );

  test('deferred queue reserves only its largest import copy and remains recoverable', () async {
    expect(await upload([1, 2, 3, 4]), 202);
    final entry = (await transfer.takePending()).single;
    await transfer.finish(entry.id, succeeded: false);
    free = 6; // 一字节新文件 + 四字节旧文件副本 + 两字节余量，需要七字节。
    expect(await upload([9]), 507);
    expect(transfer.state.pendingCount, 1);
    expect(await File.fromUri(entry.locations.single).readAsBytes(), [
      1,
      2,
      3,
      4,
    ]);
    free = 7;
    expect(await upload([9]), 202);
    expect(transfer.state.pendingCount, 2);
  });
}
