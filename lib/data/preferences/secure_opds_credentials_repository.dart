import 'dart:convert';

import 'package:fbooks/application/opds/opds_url_credentials.dart';

import 'package:fbooks/data/storage/secure_credential_storage.dart';

import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_credentials_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureOpdsCredentialsRepository implements OpdsCredentialsRepository {
  SecureOpdsCredentialsRepository({FlutterSecureStorage? storage})
    : _storage = SecureCredentialStorage(storage: storage);

  final SecureCredentialStorage _storage;

  @override
  Future<void> delete(String sourceId) async {
    await _storage.delete(key: _usernameKey(sourceId));
    await _storage.delete(key: _passwordKey(sourceId));
    await _storage.delete(key: _urlKey(sourceId));
  }

  @override
  Future<OpdsCredentials?> load(String sourceId) async {
    final encoded = await _storage.read(key: _urlKey(sourceId));
    if (encoded != null) {
      final data = jsonDecode(encoded) as Map<String, dynamic>;
      final urlData = data['url'] as Map<String, dynamic>?;
      return OpdsCredentials(
        username: data['username'] as String,
        password: data['password'] as String,
        url: urlData == null ? null : OpdsUrlCredentials.fromJson(urlData),
        migrationTargetId: data['migrationTargetId'] as String?,
        migrationEndpoint: data['migrationEndpoint'] as String?,
        migrationPreviousIds:
            (data['migrationPreviousIds'] as List? ?? const []).cast<String>(),
      );
    }
    // 兼容此前分开保存的 Basic 认证；新写入使用单个安全记录。
    final username = await _storage.read(key: _usernameKey(sourceId));
    final password = await _storage.read(key: _passwordKey(sourceId));
    if (username == null || password == null) return null;
    return OpdsCredentials(username: username, password: password);
  }

  @override
  Future<void> save(String sourceId, OpdsCredentials credentials) async {
    final url = credentials.url;
    await _storage.write(
      key: _urlKey(sourceId),
      value: jsonEncode({
        'username': credentials.username,
        'password': credentials.password,
        if (url != null) 'url': url.toJson(),
        if (credentials.migrationTargetId != null)
          'migrationTargetId': credentials.migrationTargetId,
        if (credentials.migrationEndpoint != null)
          'migrationEndpoint': credentials.migrationEndpoint,
        if (credentials.migrationPreviousIds.isNotEmpty)
          'migrationPreviousIds': credentials.migrationPreviousIds,
      }),
    );
  }

  String _urlKey(String sourceId) =>
      'fbooks.opds.${_keyPart(sourceId)}.authentication';

  String _usernameKey(String sourceId) =>
      'fbooks.opds.${_keyPart(sourceId)}.username';

  String _passwordKey(String sourceId) =>
      'fbooks.opds.${_keyPart(sourceId)}.password';

  String _keyPart(String sourceId) => base64Url.encode(utf8.encode(sourceId));
}
