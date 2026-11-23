import 'dart:io';

import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';

// 独立进程契约：实际 OS 锁必须让另一个进程的维护保守跳过。
Future<void> main(List<String> arguments) async {
  final root = Directory(arguments.first);
  final mode = arguments.length > 1 ? arguments[1] : 'lease';
  if (mode == 'gate') {
    final handle = await File('${root.path}/.maintenance-lock')
        .open(mode: FileMode.append);
    try {
      await handle.lock(FileLock.exclusive);
      stdout.writeln('ready');
      await stdin.first;
    } finally {
      await handle.close();
    }
    return;
  }
  if (mode == 'session') {
    final lease = await FlowConversionCacheGuard(root).acquire();
    try {
      // 此时没有文件操作，仍须保护稍后才读取的章节。
      stdout.writeln('ready');
      await stdin.first;
    } finally {
      await lease.close();
    }
    return;
  }
  await FlowConversionCacheGuard(root).use(() async {
    if (mode == 'stage') {
      // 复现发布者已登记租约、暂存尚未成为 head 时被暂停／终止的边界。
      final stage = await Directory(arguments[2]).createTemp('.stage-');
      await File('${stage.path}/document.json').writeAsString('in flight');
    }
    stdout.writeln('ready');
    await stdin.first;
  });
}
