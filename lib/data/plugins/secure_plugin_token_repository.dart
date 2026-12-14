import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/data/storage/secure_credential_storage.dart';

class SecurePluginTokenRepository implements MansouTokenRepository {
  SecurePluginTokenRepository({SecureCredentialStorage? storage})
    : _storage = storage ?? SecureCredentialStorage();
  final SecureCredentialStorage _storage;
  @override
  Future<String?> load(String sourceId) => _storage.read(key: sourceId);
  @override
  Future<void> save(String sourceId, String? token) => token == null
      ? _storage.delete(key: sourceId)
      : _storage.write(key: sourceId, value: token);
}
