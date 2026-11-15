import 'dart:async';
import 'dart:io';

import 'package:fbooks/application/library/system_file_open.dart';
import 'package:flutter/services.dart';

class MethodChannelSystemFileOpenSource implements SystemFileOpenSource {
  MethodChannelSystemFileOpenSource({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('fbooks/system_file_open') {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'filesAvailable') _changes.add(null);
    });
  }

  final MethodChannel _channel;
  Future<void>? _connection;
  final _changes = StreamController<void>.broadcast(sync: true);
  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<SystemFileOpenRequest>> takePending() async {
    try {
      await (_connection ??= _channel.invokeMethod<void>('connect'));
    } catch (_) {
      _connection = null;
      rethrow;
    }
    final pending =
        await _channel.invokeListMethod<Object?>('takePending') ?? [];
    final requests = <SystemFileOpenRequest>[];
    try {
      for (final value in pending) {
        final row = value as Map;
        final id = row['id'] as String;
        final locations = (row['urls'] as List)
            .cast<String>()
            .map(Uri.parse)
            .toList();
        if (locations.isEmpty ||
            locations.any((uri) => uri.scheme != 'file' || uri.path.isEmpty)) {
          throw const FormatException('Invalid system file locations');
        }
        requests.add(
          SystemFileOpenRequest(
            id: id,
            locations: locations,
            persistent: row['persistent'] == true,
          ),
        );
      }
    } catch (_) {
      // 整批校验失败时，释放已取走的全部原生访问权。
      for (final row in pending.whereType<Map>()) {
        if (row['id'] case final String id) {
          await finish(id, succeeded: row['persistent'] != true);
        }
      }
      rethrow;
    }
    return requests;
  }

  @override
  Future<void> finish(String id, {bool succeeded = true}) =>
      _channel.invokeMethod<void>(succeeded ? 'finish' : 'defer', id);

  @override
  Future<void> retryPending() => _channel.invokeMethod<void>('retryPending');

  Future<void> close() async {
    _channel.setMethodCallHandler(null);
    await _changes.close();
  }
}

class CommandLineSystemFileOpenSource implements SystemFileOpenSource {
  CommandLineSystemFileOpenSource(List<String> arguments) {
    var pathsOnly = false;
    final locations = <Uri>[];
    for (final argument in arguments) {
      if (argument == '--' && !pathsOnly) {
        pathsOnly = true;
        continue;
      }
      if (argument.isEmpty || !pathsOnly && argument.startsWith('-')) continue;
      final uri = Uri.tryParse(argument);
      if (uri?.scheme == 'file') {
        locations.add(uri!.normalizePath());
      } else if (uri?.hasScheme != true ||
          Platform.isWindows && RegExp(r'^[A-Za-z]:[\\/]').hasMatch(argument)) {
        locations.add(File(argument).absolute.uri.normalizePath());
      }
    }
    _pending = locations.isEmpty
        ? []
        : [SystemFileOpenRequest(id: 'command-line', locations: locations)];
  }

  late List<SystemFileOpenRequest> _pending;
  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<List<SystemFileOpenRequest>> takePending() async {
    final requests = _pending;
    _pending = [];
    return requests;
  }

  @override
  Future<void> finish(String id, {bool succeeded = true}) async {}
  @override
  Future<void> retryPending() async {}
}
