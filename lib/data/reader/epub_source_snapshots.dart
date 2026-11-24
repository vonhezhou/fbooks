import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';

/// 在转换期间保护有界磁盘输入快照，结束后清理本次文件。
class EpubSourceSnapshots {
  EpubSourceSnapshots(this.root, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  factory EpubSourceSnapshots.temporary() => EpubSourceSnapshots(
    Directory('${Directory.systemTemp.path}/fbooks-epub-inputs-v1'),
  );

  final Directory root;
  final DateTime Function() _now;
  static const grace = Duration(days: 7);

  /// 流式复制并核对 [digest] 后，在租约内执行 [consume]。
  ///
  /// 调用方须等待 worker 退出才结束回调，确保输入文件关闭后再删除快照。
  Future<T> use<T>(
    File source,
    String digest,
    void Function() checkCancelled,
    Future<T> Function(File snapshot) consume,
  ) async {
    checkCancelled();
    if (await source.length() > EpubFlowConverter.maxArchiveBytes) {
      throw const FormatException('EPUB archive budget exceeded');
    }
    final type = await FileSystemEntity.type(root.path, followLinks: false);
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.directory) {
      throw const FormatException('Invalid EPUB source snapshot directory');
    }
    await root.create(recursive: true);
    if (await FileSystemEntity.type(root.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FormatException('Invalid EPUB source snapshot directory');
    }
    final guard = FlowConversionCacheGuard(root);
    await guard.maintain(() async {
      final cutoff = _now().subtract(grace);
      await for (final entry in root.list(followLinks: false)) {
        final name = entry.uri.pathSegments
            .where((part) => part.isNotEmpty)
            .last;
        if (entry is Directory &&
            RegExp(r'^\.input-[A-Za-z0-9]{6,64}$').hasMatch(name) &&
            (await entry.stat()).modified.isBefore(cutoff)) {
          await entry.delete(recursive: true);
        }
      }
    });
    return guard.use(() async {
      checkCancelled();
      final directory = await root.createTemp('.input-');
      try {
        final snapshot = File('${directory.path}/source.epub');
        final result = _DigestSink();
        final hash = sha256.startChunkedConversion(result);
        final output = await snapshot.open(mode: FileMode.write);
        try {
          var count = 0;
          await for (final chunk in source.openRead()) {
            checkCancelled();
            count += chunk.length;
            if (count > EpubFlowConverter.maxArchiveBytes) {
              throw const FormatException('EPUB archive budget exceeded');
            }
            hash.add(chunk);
            await output.writeFrom(chunk);
          }
          hash.close();
          await output.flush();
        } finally {
          await output.close();
        }
        checkCancelled();
        if (result.value?.toString() != digest) {
          throw const FormatException('EPUB source changed during conversion');
        }
        return await consume(snapshot);
      } finally {
        await directory.delete(recursive: true);
      }
    });
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
