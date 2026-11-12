import 'dart:typed_data';

const maxReaderFontBytes = 40 * 1024 * 1024;

void validateFont(Uint8List bytes) {
  if (bytes.length < 12 || bytes.length > maxReaderFontBytes) {
    throw const FormatException('Invalid font size (maximum 40 MiB)');
  }
  final data = ByteData.sublistView(bytes);
  final signature = data.getUint32(0);
  if (signature != 0x00010000 && signature != 0x4f54544f) {
    throw const FormatException(
      'Only TrueType and OpenType fonts are supported',
    );
  }
  final count = data.getUint16(4);
  if (count == 0 || 12 + count * 16 > bytes.length) {
    throw const FormatException('Invalid font directory');
  }
  final tags = <String>{};
  for (var index = 0; index < count; index++) {
    final start = 12 + index * 16;
    final tag = String.fromCharCodes(bytes.sublist(start, start + 4));
    final offset = data.getUint32(start + 8);
    final length = data.getUint32(start + 12);
    if (!tags.add(tag) ||
        offset < 12 + count * 16 ||
        length == 0 ||
        offset + length > bytes.length) {
      throw const FormatException('Invalid font table');
    }
  }
  if (!tags.containsAll(['head', 'maxp', 'cmap', 'name']) ||
      !(tags.contains('glyf') && tags.contains('loca') ||
          tags.contains('CFF ') ||
          tags.contains('CFF2'))) {
    throw const FormatException('Missing font tables');
  }
}
