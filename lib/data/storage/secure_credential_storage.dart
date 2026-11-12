import 'package:fbooks/application/credentials/credential_storage_exception.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:logging/logging.dart';

final _logger = Logger('credentials.storage');

class SecureCredentialStorage {
  SecureCredentialStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage(),
      _usesMacosKeychain =
          storage == null && defaultTargetPlatform == TargetPlatform.macOS;

  static const _channel = MethodChannel('fbooks/credentials');
  final FlutterSecureStorage _storage;
  final bool _usesMacosKeychain;

  Future<String?> read({required String key}) => _perform(
    'read',
    () => _usesMacosKeychain
        ? _channel.invokeMethod<String>('read', {'key': key})
        : _storage.read(key: key),
  );

  Future<void> write({required String key, required String value}) => _perform(
    'write',
    () => _usesMacosKeychain
        ? _channel.invokeMethod<void>('write', {'key': key, 'value': value})
        : _storage.write(key: key, value: value),
  );

  Future<void> delete({required String key}) => _perform(
    'delete',
    () => _usesMacosKeychain
        ? _channel.invokeMethod<void>('delete', {'key': key})
        : _storage.delete(key: key),
  );

  Future<T> _perform<T>(String operation, Future<T> Function() action) async {
    try {
      return await action();
    } on PlatformException catch (error) {
      _logger.warning(
        'Credential operation failed: operation=$operation, code=${error.code}.',
      );
      throw CredentialStorageException(error.code);
    }
  }
}
