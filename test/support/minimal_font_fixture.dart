import 'dart:typed_data';

// 只供容器校验与外部字体引擎替身使用，非可渲染的字形字体。
Uint8List containerFont() {
  const tags = ['head', 'maxp', 'cmap', 'name', 'glyf', 'loca'];
  final bytes = Uint8List(12 + tags.length * 20);
  final data = ByteData.sublistView(bytes);
  data.setUint32(0, 0x00010000);
  data.setUint16(4, tags.length);
  for (var index = 0; index < tags.length; index++) {
    final start = 12 + index * 16;
    bytes.setRange(start, start + 4, tags[index].codeUnits);
    data.setUint32(start + 8, 12 + tags.length * 16 + index * 4);
    data.setUint32(start + 12, 4);
  }
  return bytes;
}
