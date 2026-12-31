/// 界面只能管理密钥，不读取已保存的明文。
abstract interface class MimoApiKeyStore {
  Future<bool> hasKey();
  Future<void> save(String key);
  Future<void> clear();
}
