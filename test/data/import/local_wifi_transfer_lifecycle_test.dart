import 'dart:async';
import 'dart:io';

import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/data/import/local_wifi_transfer.dart';
import 'package:flutter_test/flutter_test.dart';

class _Server extends Fake implements HttpServer {
  final requests = StreamController<HttpRequest>();
  void Function()? ended;
  bool closed = false;

  @override
  int get port => 12345;

  @override
  set idleTimeout(Duration? value) {}

  @override
  StreamSubscription<HttpRequest> listen(
    void Function(HttpRequest)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    ended = onDone;
    return requests.stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  Future<HttpServer> close({bool force = false}) async {
    closed = true;
    await requests.close();
    return this;
  }
}

void main() {
  const address = WifiTransferAddress(address: '127.0.0.1', name: 'Test');
  late Directory directory;
  late LocalWifiTransfer transfer;
  late List<_Server> servers;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fbooks-wifi-lifecycle-');
    servers = [];
    transfer = LocalWifiTransfer(
      directory: () async => directory,
      bind: (_, _) async {
        final server = _Server();
        servers.add(server);
        return server;
      },
    );
    await transfer.start(address);
  });

  tearDown(() async {
    await transfer.close();
    await directory.delete(recursive: true);
  });

  test('listener completion clears its obsolete address and code', () async {
    await servers.single.requests.close();
    await Future<void>.delayed(Duration.zero);

    expect(transfer.state.running, isFalse);
    expect(transfer.state.url, isNull);
    expect(transfer.state.code, isNull);
    expect(transfer.state.error, isA<HttpException>());
    expect(servers.single.closed, isTrue);
    expect(await transfer.takePending(), isEmpty);
  });

  test('listener error stops reception and retains the failure', () async {
    const error = SocketException('Network interface disappeared');
    servers.single.requests.addError(error);
    await Future<void>.delayed(Duration.zero);

    expect(transfer.state.running, isFalse);
    expect(transfer.state.error, same(error));
    expect(servers.single.closed, isTrue);
    expect(await transfer.takePending(), isEmpty);
  });

  test(
    'late completion from the previous listener preserves a new one',
    () async {
      final old = servers.single;
      await transfer.start(address);
      final current = transfer.state;
      old.ended?.call();
      await Future<void>.delayed(Duration.zero);

      expect(transfer.state.running, isTrue);
      expect(transfer.state.url, current.url);
      expect(transfer.state.code, current.code);
      expect(transfer.state.error, isNull);
      expect(servers.last.closed, isFalse);
    },
  );
}
