import 'dart:convert';

import 'package:fbooks/data/storage/secure_credential_storage.dart';

import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureFileCredentials implements MansouTokenRepository {
  final String namespace;
  SecureFileCredentials(this.namespace, {FlutterSecureStorage? storage})
    : _storage = SecureCredentialStorage(storage: storage);

  final SecureCredentialStorage _storage;

  String _key(String sourceId) =>
      'fbooks.$namespace.${base64Url.encode(utf8.encode(sourceId))}.token';

  @override
  Future<String?> load(String sourceId) => _storage.read(key: _key(sourceId));

  @override
  Future<void> save(String sourceId, String? token) => token == null
      ? _storage.delete(key: _key(sourceId))
      : _storage.write(key: _key(sourceId), value: token);
}
