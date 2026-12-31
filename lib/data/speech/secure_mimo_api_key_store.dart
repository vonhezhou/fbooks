import 'package:fbooks/data/storage/secure_credential_storage.dart';
import 'package:fbooks/domain/speech/mimo_api_key_store.dart';
import 'package:tts_flow_mimo/tts_flow_mimo.dart';

final class SecureMimoApiKeyStore implements MimoApiKeyStore {
  SecureMimoApiKeyStore({SecureCredentialStorage? storage})
    : _storage = storage ?? SecureCredentialStorage();

  static const _key = 'fbooks.speech.mimo.apiKey';
  final SecureCredentialStorage _storage;

  @override
  Future<bool> hasKey() async =>
      (await _storage.read(key: _key))?.isNotEmpty ?? false;

  @override
  Future<void> save(String key) async {
    final value = key.trim();
    if (value.isEmpty || value.contains(RegExp(r'[^!-~]'))) {
      throw const FormatException('Invalid MiMo API key');
    }
    await _storage.write(key: _key, value: value);
  }

  @override
  Future<void> clear() => _storage.delete(key: _key);

  Future<MimoTtsEngine> createEngine() async {
    final key = await _storage.read(key: _key);
    if (key == null || key.isEmpty) throw StateError('Missing MiMo API key');
    return MimoTtsEngine(
      apiKey: key,
      requireDone: true,
      bodyIdleTimeout: const Duration(seconds: 30),
    );
  }
}
