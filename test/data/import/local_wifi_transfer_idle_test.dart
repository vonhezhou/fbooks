import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/data/import/local_wifi_transfer.dart';
import 'package:flutter_test/flutter_test.dart';

// 只替换计时边界；上传、落盘与会话生命周期使用真实实现。
class _IdleTimer extends Fake implements Timer {
  _IdleTimer(this.duration, this.callback);
  final Duration duration;
  final void Function() callback;
  bool active = true;

  @override
  bool get isActive => active;

  @override
  void cancel() => active = false;

  void fire({bool evenIfCancelled = false}) {
    if (!active && !evenIfCancelled) return;
    active = false;
    callback();
  }
}

void main() {
  const address = WifiTransferAddress(address: '127.0.0.1', name: 'Test');
  late Directory root;
  late LocalWifiTransfer transfer;
  late HttpClient client;
  late List<_IdleTimer> timers;
  late StreamController<_IdleTimer> armed;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-wifi-idle-');
    timers = [];
    armed = StreamController<_IdleTimer>.broadcast();
    client = HttpClient();
    transfer = LocalWifiTransfer(
      directory: () async => root,
      createTimer: (duration, callback) {
        final timer = _IdleTimer(duration, callback);
        timers.add(timer);
        armed.add(timer);
        return timer;
      },
    );
    await transfer.start(address);
  });

  tearDown(() async {
    client.close(force: true);
    await transfer.close();
    await armed.close();
    await root.delete(recursive: true);
  });

  Future<int> upload(String name, String content) async {
    final request = await client.postUrl(
      transfer.state.url!.replace(
        path: '/upload',
        queryParameters: {'name': name},
      ),
    );
    request.headers.set('X-Fbooks-Code', transfer.state.code!);
    request.add(utf8.encode(content));
    final response = await request.close();
    await response.drain<void>();
    return response.statusCode;
  }

  Future<void> expire(_IdleTimer timer) async {
    final stopped = transfer.states.firstWhere((s) => !s.running);
    timer.fire();
    await stopped;
  }

  test('ten idle minutes close reception and clear credentials', () async {
    expect(timers.single.duration, const Duration(minutes: 10));
    await expire(timers.single);
    expect(transfer.state.url, isNull);
    expect(transfer.state.code, isNull);
    expect(transfer.state.error, isNull);
    await transfer.start(address);
    expect(await upload('reopened.txt', 'Available again'), 202);
  });

  test(
    'pending import pauses idle time and failed bytes survive later expiry',
    () async {
      final old = timers.single;
      expect(await upload('book.txt', 'Keep this book'), 202);
      expect(timers, hasLength(1));
      final pending = (await transfer.takePending()).single;
      final rearmed = armed.stream.first;
      await transfer.finish(pending.id, succeeded: false);
      final current = await rearmed;
      expect(old.isActive, isFalse);
      expect(current.duration, const Duration(minutes: 10));
      await expire(current);
      expect(
        await File.fromUri(pending.locations.single).readAsString(),
        'Keep this book',
      );
    },
  );

  test(
    'an active upload outlives idle expiry and failure restarts idle time',
    () async {
      final old = timers.single;
      final url = transfer.state.url!;
      final socket = await Socket.connect(url.host, url.port);
      addTearDown(socket.destroy);
      final receiving = transfer.states.firstWhere(
        (s) => s.receivedBytes >= 65536,
      );
      socket.write(
        'POST /upload?name=interrupted.txt HTTP/1.1\r\n'
        'Host: ${url.authority}\r\n'
        'X-Fbooks-Code: ${transfer.state.code}\r\n'
        'Content-Length: 131072\r\n\r\n',
      );
      socket.add(List.filled(65536, 1));
      await socket.flush();
      await receiving;
      expect(old.isActive, isFalse);
      old.fire(evenIfCancelled: true);
      // 等待同一串行队列，确保旧回调已被处理。
      await Future<void>.delayed(Duration.zero);
      expect(transfer.state.running, isTrue);
      expect(transfer.state.fileName, 'interrupted.txt');
      final rearmed = armed.stream.first;
      socket.destroy();
      final current = await rearmed;
      expect(transfer.state.running, isTrue);
      expect(await transfer.takePending(), isEmpty);
      expect(await root.list().toList(), isEmpty);
      await expire(current);
      expect(transfer.state.running, isFalse);
    },
  );

  test(
    'stop cancels idle time and old expiry cannot stop a new session',
    () async {
      final old = timers.single;
      await transfer.stop();
      expect(old.isActive, isFalse);
      await transfer.start(address);
      old.fire(evenIfCancelled: true);
      await Future<void>.delayed(Duration.zero);
      expect(transfer.state.running, isTrue);
      expect(await upload('new-session.txt', 'Still receiving'), 202);
    },
  );
  test('an active upload completes after the old idle deadline', () async {
    final old = timers.single;
    final receiving = transfer.states.firstWhere((s) => s.fileName != null);
    final request = await client.postUrl(
      transfer.state.url!.replace(
        path: '/upload',
        queryParameters: {'name': 'slow.txt'},
      ),
    );
    request.contentLength = 4;
    request.headers.set('X-Fbooks-Code', transfer.state.code!);
    request.add([1, 2]);
    await request.flush();
    await receiving;
    old.fire(evenIfCancelled: true);
    await Future<void>.delayed(Duration.zero);
    expect(transfer.state.running, isTrue);
    request.add([3, 4]);
    final response = await request.close();
    expect(response.statusCode, 202);
    await response.drain<void>();
    expect(timers, hasLength(1));
    final pending = (await transfer.takePending()).single;
    expect(await File.fromUri(pending.locations.single).readAsBytes(), [
      1,
      2,
      3,
      4,
    ]);
    final rearmed = armed.stream.first;
    await transfer.finish(pending.id);
    final current = await rearmed;
    await expire(current);
    expect(transfer.state.pendingCount, 0);
  });
}
