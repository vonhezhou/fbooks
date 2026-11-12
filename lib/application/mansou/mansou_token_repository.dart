abstract interface class MansouTokenRepository {
  Future<String?> load(String sourceId);

  /// null 表示服务器使用无认证模式，删除已存 Token。
  Future<void> save(String sourceId, String? token);
}
