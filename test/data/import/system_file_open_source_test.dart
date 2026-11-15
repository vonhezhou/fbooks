import 'dart:async';
import 'dart:io';

import 'package:fbooks/data/import/system_file_open_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/system_open');

  test('command line paths and file URLs are delivered once, preserving spaces and non-ASCII text', () async {
    final uri = Uri.file('/tmp/中文 book.txt');
    final source = CommandLineSystemFileOpenSource([
      '--unknown',
      uri.toString(),
      'relative book.txt',
      'folder/../normalized.txt',
      'https://example.org/book.txt',
      '--',
      '-book.txt',
    ]);
    final request = (await source.takePending()).single;
    expect(request.locations, [
      uri,
      File('relative book.txt').absolute.uri,
      File('normalized.txt').absolute.uri,
      File('-book.txt').absolute.uri,
    ]);
    await source.finish(request.id);
    expect(await source.takePending(), isEmpty);
  });

  test('native startup queue, availability notifications and completion use the same channel', () async {
    final calls = <MethodCall>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return call.method == 'takePending'
          ? [
              {
                'id': 'one',
                'urls': ['file:///tmp/book.txt'],
              },
            ]
          : null;
    });
    addTearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final source = MethodChannelSystemFileOpenSource(channel: channel);
    addTearDown(source.close);
    final changed = source.changes.first;
    final reply = Completer<void>();
    binding.channelBuffers.push(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('filesAvailable'),
      ),
      (_) => reply.complete(),
    );
    await reply.future;
    await changed;
    final request = (await source.takePending()).single;
    expect(request.locations.single, Uri.file('/tmp/book.txt'));
    await source.finish(request.id);
    expect(calls.map((call) => call.method), [
      'connect',
      'takePending',
      'finish',
    ]);
    expect(calls.last.arguments, 'one');
  });

  test('malformed native batches release every consumed request before reporting failure', () async {
    final released = <String>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'finish') released.add(call.arguments as String);
      return call.method == 'takePending'
          ? [
              {
                'id': 'valid',
                'urls': ['file:///tmp/book.txt'],
              },
              {
                'id': 'invalid',
                'urls': ['https://example.org/book.txt'],
              },
            ]
          : null;
    });
    addTearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final source = MethodChannelSystemFileOpenSource(channel: channel);
    addTearDown(source.close);
    await expectLater(source.takePending(), throwsFormatException);
    expect(released, ['valid', 'invalid']);
  });
  test(
    'persistent native requests defer on failure and retry explicitly',
    () async {
      final calls = <MethodCall>[];
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return call.method == 'takePending'
            ? [
                {
                  'id': 'share-one',
                  'urls': ['file:///tmp/book.txt'],
                  'persistent': true,
                },
              ]
            : null;
      });
      addTearDown(
        () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final source = MethodChannelSystemFileOpenSource(channel: channel);
      addTearDown(source.close);
      final request = (await source.takePending()).single;
      expect(request.persistent, true);
      await source.finish(request.id, succeeded: false);
      await source.retryPending();
      await source.finish(request.id);
      expect(calls.map((call) => call.method), [
        'connect',
        'takePending',
        'defer',
        'retryPending',
        'finish',
      ]);
    },
  );
  test('failed connection can reconnect and malformed persistent batches are retained', () async {
    var connections = 0;
    final deferred = <String>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'connect' && ++connections == 1) {
        throw PlatformException(code: 'startup');
      }
      if (call.method == 'defer') deferred.add(call.arguments as String);
      return call.method == 'takePending'
          ? [
              {
                'id': 'share-invalid',
                'urls': ['https://example.org/book.txt'],
                'persistent': true,
              },
            ]
          : null;
    });
    addTearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final source = MethodChannelSystemFileOpenSource(channel: channel);
    addTearDown(source.close);
    await expectLater(source.takePending(), throwsA(isA<PlatformException>()));
    await expectLater(source.takePending(), throwsFormatException);
    expect(deferred, ['share-invalid']);
  });
}
