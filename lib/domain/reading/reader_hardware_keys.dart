enum ReaderVolumeKey { up, down }

abstract interface class ReaderHardwareKeys {
  bool get supportsVolumeKeys;

  /// 按阅读器实例登记；传 null 释放该实例的接收资格。
  Future<void> setVolumeKeyHandler(
    Object owner,
    void Function(ReaderVolumeKey)? handler,
  );

  Future<void> dispose();
}
