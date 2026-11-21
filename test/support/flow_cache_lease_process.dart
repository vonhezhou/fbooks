import 'dart:io';

import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';

// 独立进程契约：实际 OS 锁必须让另一个进程的维护保守跳过。
Future<void> main(List<String> arguments) async {
  await FlowConversionCacheGuard(Directory(arguments.single)).use(() async {
    stdout.writeln('ready');
    await stdin.first;
  });
}
