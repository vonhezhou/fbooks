import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';
import 'package:fbooks/data/reader/reader_sha256.dart';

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
    final snapshot = await open(
      source,
      expectedDigest: digest,
      checkCancelled: checkCancelled,
    );
    try {
      return await consume(snapshot.file);
    } finally {
      await snapshot.close();
    }
  }

  /// 长期阅读句柄由调用方在 worker 退出后关闭；空预算保留旧兼容输入范围。
  Future<EpubSourceSnapshot> open(
    File source, {
    String? expectedDigest,
    void Function()? checkCancelled,
    int? maxArchiveBytes = EpubFlowConverter.maxArchiveBytes,
    String snapshotName = 'source.epub',
  }) async {
    if (snapshotName != 'source.epub' &&
        snapshotName != 'source.pdf' &&
        snapshotName != 'source.cbz') {
      throw ArgumentError.value(snapshotName, 'snapshotName');
    }
    final check = checkCancelled ?? () {};
    check();
    final sourceLength = await source.length();
    if (maxArchiveBytes != null && sourceLength > maxArchiveBytes) {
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
    final lease = await guard.acquire();
    Directory? directory;
    try {
      check();
      directory = await root.createTemp('.input-');
      final snapshot = File('${directory.path}/$snapshotName');
      final result = _DigestSink();
      final algorithm = readerSha256(
        nativeEligible: sourceLength >= 1024 * 1024,
      );
      final output = await snapshot.open(mode: FileMode.write);
      ByteConversionSink? activeHash;
      try {
        final hash = activeHash = algorithm.startChunkedConversion(result);
        var count = 0;
        await for (final chunk in source.openRead()) {
          check();
          count += chunk.length;
          if (maxArchiveBytes != null && count > maxArchiveBytes) {
            throw const FormatException('EPUB archive budget exceeded');
          }
          hash.add(chunk);
          await output.writeFrom(chunk);
        }
        hash.close();
        await output.flush();
      } finally {
        try {
          activeHash?.close();
        } finally {
          await output.close();
        }
      }
      check();
      final digest = result.value!.toString();
      if (expectedDigest != null && digest != expectedDigest) {
        throw const FormatException('EPUB source changed during conversion');
      }
      return EpubSourceSnapshot._(snapshot, digest, directory, lease);
    } catch (_) {
      try {
        await directory?.delete(recursive: true);
      } finally {
        await lease.close();
      }
      rethrow;
    }
  }
}

/// 包内文件流存活期间保持租约，关闭先删除副本再释放保护。
class EpubSourceSnapshot {
  EpubSourceSnapshot._(this.file, this.digest, this._directory, this._lease);
  final File file;
  final String digest;
  final Directory _directory;
  final FlowConversionCacheLease _lease;
  Future<void>? _closing;

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    try {
      await _directory.delete(recursive: true);
    } finally {
      await _lease.close();
    }
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
