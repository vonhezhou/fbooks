import 'dart:io';

import 'package:fbooks/domain/reading/reader_hardware_keys.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

class PlatformReaderHardwareKeys implements ReaderHardwareKeys {
  PlatformReaderHardwareKeys({MethodChannel? channel, bool? supportsVolumeKeys})
    : _channel = channel ?? const MethodChannel('fbooks/reader_hardware_keys'),
      supportsVolumeKeys = supportsVolumeKeys ?? Platform.isAndroid {
    if (this.supportsVolumeKeys) _channel.setMethodCallHandler(_receive);
  }

  final MethodChannel _channel;
  @override
  final bool supportsVolumeKeys;
  final _handlers = <Object, void Function(ReaderVolumeKey)>{};
  Object? _owner;
  int _session = 0;
  bool _retry = false;
  bool _disposed = false;
  Future<void> _writes = Future.value();

  Future<void> _receive(MethodCall call) async {
    if (_disposed || call.method != 'volumeKey') return;
    final arguments = call.arguments;
    if (arguments is! Map || arguments['session'] != _session) return;
    final key = switch (arguments['key']) {
      'up' => ReaderVolumeKey.up,
      'down' => ReaderVolumeKey.down,
      _ => null,
    };
    if (key != null) _handlers[_owner]?.call(key);
  }

  @override
  Future<void> setVolumeKeyHandler(
    Object owner,
    void Function(ReaderVolumeKey)? handler,
  ) {
    if (_disposed || !supportsVolumeKeys) return Future.value();
    if (handler == null) {
      _handlers.remove(owner);
    } else {
      _handlers[owner] = handler;
    }
    final active = _handlers.keys.lastOrNull;
    if (identical(active, _owner) && !_retry) return _writes;
    _owner = active;
    _retry = false;
    final session = ++_session;
    final operation = _writes
        .catchError((Object _) {})
        .then(
          (_) => _channel.invokeMethod<void>('setVolumeKeys', {
            'enabled': active != null,
            'session': session,
          }),
        );
    _writes = operation;
    return operation.catchError((Object error, StackTrace stack) {
      if (session == _session) _retry = true;
      Error.throwWithStackTrace(error, stack);
    });
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _handlers.clear();
    if (supportsVolumeKeys) {
      try {
        await _writes.catchError((Object _) {});
        await _channel.invokeMethod<void>('setVolumeKeys', {
          'enabled': false,
          'session': ++_session,
        });
      } catch (error, stack) {
        Logger('ReaderHardwareKeys').warning(
          'Unable to release platform volume keys',
          error.runtimeType,
          stack,
        );
      } finally {
        _channel.setMethodCallHandler(null);
      }
    }
  }
}
