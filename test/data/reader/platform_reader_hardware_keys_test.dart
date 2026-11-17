import 'dart:async';

import 'package:fbooks/data/reader/platform_reader_hardware_keys.dart';
import 'package:fbooks/domain/reading/reader_hardware_keys.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('fbooks/test_reader_hardware_keys');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late PlatformReaderHardwareKeys input;
  late List<MethodCall> calls;
  Future<void> receive(int session, String key) async {
    final done = Completer<void>();
    messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('volumeKey', {'session': session, 'key': key}),
      ),
      (_) => done.complete(),
    );
    await done.future;
  }

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    input = PlatformReaderHardwareKeys(
      channel: channel,
      supportsVolumeKeys: true,
    );
  });
  tearDown(() async {
    await input.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('focus transfer rejects stale events and releasing the old pane preserves the new owner', () async {
    final left = Object(), right = Object();
    final events = <String>[];
    await input.setVolumeKeyHandler(
      left,
      (key) => events.add('left:${key.name}'),
    );
    final leftSession = calls.last.arguments['session'] as int;
    await receive(leftSession, 'down');
    await input.setVolumeKeyHandler(
      right,
      (key) => events.add('right:${key.name}'),
    );
    final rightSession = calls.last.arguments['session'] as int;
    final count = calls.length;
    await input.setVolumeKeyHandler(left, null);
    expect(calls, hasLength(count));
    await receive(leftSession, 'down');
    await receive(rightSession, 'up');
    expect(events, ['left:down', 'right:up']);
    await input.setVolumeKeyHandler(right, null);
    expect(calls.last.arguments['enabled'], false);
    await receive(rightSession, 'down');
    expect(events, hasLength(2));
  });

  test('failed native configuration can retry for the same owner', () async {
    var fail = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (fail) throw PlatformException(code: 'failed');
      return null;
    });
    final owner = Object();
    final events = <ReaderVolumeKey>[];
    await expectLater(
      input.setVolumeKeyHandler(owner, events.add),
      throwsA(isA<PlatformException>()),
    );
    fail = false;
    await input.setVolumeKeyHandler(owner, events.add);
    expect(calls, hasLength(2));
    await receive(calls.last.arguments['session'] as int, 'down');
    expect(events, [ReaderVolumeKey.down]);
  });

  test('native writes remain ordered while pane ownership changes', () async {
    final pending = Completer<void>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (calls.length == 1) await pending.future;
      return null;
    });
    final first = input.setVolumeKeyHandler(Object(), (_) {});
    final latest = <ReaderVolumeKey>[];
    final second = input.setVolumeKeyHandler(Object(), latest.add);
    await Future<void>.delayed(Duration.zero);
    expect(calls, hasLength(1));
    await receive(calls.single.arguments['session'] as int, 'down');
    expect(latest, isEmpty);
    pending.complete();
    await Future.wait([first, second]);
    expect(calls, hasLength(2));
    await receive(calls.last.arguments['session'] as int, 'up');
    expect(latest, [ReaderVolumeKey.up]);
  });

  test('unsupported platforms keep native volume handling', () async {
    await input.dispose();
    calls.clear();
    input = PlatformReaderHardwareKeys(
      channel: channel,
      supportsVolumeKeys: false,
    );
    await input.setVolumeKeyHandler(
      Object(),
      (_) => fail('Unexpected volume event'),
    );
    await input.dispose();
    expect(calls, isEmpty);
  });
}
