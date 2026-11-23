import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as path;

// 文件锁负责进程间协调；短门锁只保护租约登记，读者仍可读取正在发布的旧快照。
class FlowConversionCacheGuard {
  FlowConversionCacheGuard(Directory root)
    : root = Directory(path.normalize(root.absolute.path)),
      _identity = root.resolveSymbolicLinksSync();

  final Directory root;
  final String _identity;
  static final _queues = <String, Future<void>>{};
  static final _active = <String, int>{};

  Future<T> use<T>(Future<T> Function() action) async {
    late Directory lease;
    late RandomAccessFile handle;
    await _gate(() async {
      lease = await root.createTemp('.lease-');
      RandomAccessFile? opened;
      try {
        handle = opened = await File(path.join(lease.path, 'lock'))
            .open(mode: FileMode.append);
        await handle.lock(FileLock.exclusive);
      } catch (_) {
        await opened?.close();
        await lease.delete(recursive: true);
        rethrow;
      }
      _active.update(_identity, (count) => count + 1, ifAbsent: () => 1);
    });
    try {
      return await action();
    } finally {
      await _gate(() async {
        await handle.close();
        try {
          await lease.delete(recursive: true);
        } finally {
          // 句柄已关闭，目录删除失败也不能永久计为活跃；残留标记仍由维护安全回收。
          final remaining = _active[_identity]! - 1;
          if (remaining == 0) {
            _active.remove(_identity);
          } else {
            _active[_identity] = remaining;
          }
        }
      });
    }
  }

  Future<bool> maintain(Future<void> Function() action) => _gate(() async {
    if ((_active[_identity] ?? 0) != 0) return false;
    final abandoned = <Directory>[];
    await for (final entity in root.list(followLinks: false)) {
      final name = path.basename(entity.path);
      if (!name.startsWith('.lease-')) continue;
      // 未知协议或链接标记不能证明已无持有者；保留产物且不删除该标记。
      if (entity is! Directory ||
          !RegExp(r'^\.lease-[A-Za-z0-9]{6,64}$').hasMatch(name)) {
        return false;
      }
      final file = File(path.join(entity.path, 'lock'));
      final type = await FileSystemEntity.type(file.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        abandoned.add(entity);
        continue;
      }
      if (type != FileSystemEntityType.file) return false;
      final handle = await file.open(mode: FileMode.append);
      try {
        try {
          await handle.lock(FileLock.exclusive);
        } on FileSystemException {
          // 其他进程仍在使用产物；不等待长转换，也不删除其暂存。
          return false;
        }
      } finally {
        await handle.close();
      }
      abandoned.add(entity);
    }
    for (final lease in abandoned) {
      await lease.delete(recursive: true);
    }
    await action();
    return true;
  }, onContention: () => false);

  Future<T> _gate<T>(
    Future<T> Function() action, {
    T Function()? onContention,
  }) async {
    if (onContention != null && _queues.containsKey(_identity)) {
      return onContention();
    }
    final previous = _queues[_identity] ?? Future<void>.value();
    final done = Completer<void>();
    _queues[_identity] = done.future;
    await previous;
    RandomAccessFile? handle;
    try {
      if (await FileSystemEntity.type(root.path, followLinks: false) !=
          FileSystemEntityType.directory) {
        throw const FormatException('Invalid conversion directory');
      }
      final file = File(path.join(root.path, '.maintenance-lock'));
      final type = await FileSystemEntity.type(file.path, followLinks: false);
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.file) {
        throw const FormatException('Invalid conversion maintenance lock');
      }
      handle = await file.open(mode: FileMode.append);
      try {
        // 移动进程可能在持门锁时挂起；回收不等待，也绝不无锁扫描／删除。
        await handle.lock(
          onContention == null
              ? FileLock.blockingExclusive
              : FileLock.exclusive,
        );
      } on FileSystemException {
        if (onContention != null) return onContention();
        rethrow;
      }
      return await action();
    } finally {
      await handle?.close();
      done.complete();
      if (identical(_queues[_identity], done.future)) _queues.remove(_identity);
    }
  }
}
