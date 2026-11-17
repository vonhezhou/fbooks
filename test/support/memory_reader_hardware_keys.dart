import 'package:fbooks/domain/reading/reader_hardware_keys.dart';

class MemoryReaderHardwareKeys implements ReaderHardwareKeys {
  final handlers = <Object, void Function(ReaderVolumeKey)>{};
  @override
  bool supportsVolumeKeys = true;

  @override
  Future<void> setVolumeKeyHandler(
    Object owner,
    void Function(ReaderVolumeKey)? handler,
  ) async {
    if (handler == null) {
      handlers.remove(owner);
    } else {
      handlers[owner] = handler;
    }
  }

  void press(ReaderVolumeKey key) {
    if (handlers.isNotEmpty) handlers.values.last(key);
  }

  @override
  Future<void> dispose() async => handlers.clear();
}
