import 'package:flutter/services.dart';

final _loads = <String, Future<void>>{};

Future<void> loadRuntimeFont(String family, List<Uint8List> faces) async {
  try {
    await (_loads[family] ??= _load(family, faces));
  } catch (_) {
    _loads.remove(family);
    rethrow;
  }
}

Future<void> _load(String family, List<Uint8List> faces) async {
  final loader = FontLoader(family);
  for (final bytes in faces) {
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
