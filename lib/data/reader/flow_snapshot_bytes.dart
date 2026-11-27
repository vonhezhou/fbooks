import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// 有界读取位置为0的新普通文件句柄，调用方负责在 finally 中关闭它。
///
/// 先检查句柄长度，再额外读取一字节检测增长；部分读取会继续到 EOF，
/// 既不依赖路径 stat 与 open 恰好指向同一文件，也不为小文件保留64KiB流缓冲。
Future<Uint8List> readFlowSnapshotBytes(
  RandomAccessFile input, {
  required int maxBytes,
}) async {
  if (maxBytes < 0) throw ArgumentError.value(maxBytes, 'maxBytes');
  final length = await input.length();
  if (length > maxBytes) throw const FormatException('Invalid conversion file');
  final bytes = Uint8List(length + 1);
  var count = 0;
  while (count < bytes.length) {
    final read = await input.readInto(bytes, count);
    if (read == 0) return Uint8List.sublistView(bytes, 0, count);
    count += read;
  }
  throw const FormatException('Conversion file changed while reading');
}

/// 在独立 worker 内检查目录及普通文件并有界读取，避免逐次 I/O 调度占用阅读路径。
///
/// 调用方仍负责摘要与正文验证；仅传路径及预算，不捕获仓储、租约或在途 Future。
Future<Uint8List?> readFlowSnapshotFile(
  String filePath, {
  required List<String> directories,
  required int maxBytes,
}) => Isolate.run(() => _readFlowSnapshotFile(filePath, directories, maxBytes));

Uint8List? _readFlowSnapshotFile(
  String filePath,
  List<String> directories,
  int maxBytes,
) {
  if (maxBytes < 0) throw ArgumentError.value(maxBytes, 'maxBytes');
  for (final directory in directories) {
    if (FileSystemEntity.typeSync(directory, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FormatException('Invalid snapshot directory');
    }
  }
  final type = FileSystemEntity.typeSync(filePath, followLinks: false);
  if (type == FileSystemEntityType.notFound) return null;
  if (type != FileSystemEntityType.file) {
    throw const FormatException('Invalid conversion file');
  }
  final input = File(filePath).openSync();
  try {
    final length = input.lengthSync();
    if (length > maxBytes) {
      throw const FormatException('Invalid conversion file');
    }
    final bytes = Uint8List(length + 1);
    var count = 0;
    while (count < bytes.length) {
      final read = input.readIntoSync(bytes, count);
      if (read == 0) return Uint8List.sublistView(bytes, 0, count);
      count += read;
    }
    throw const FormatException('Conversion file changed while reading');
  } finally {
    input.closeSync();
  }
}
