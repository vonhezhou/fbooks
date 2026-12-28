import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/local_database.dart';

/// 只用于需要同时在线的对端书库或并发读连接。Drift 按运行时类型
/// 检查重复实例，每个角色仍只允许一个活跃库，且不能共用执行器。
final class PeerDatabase extends LocalDatabase {
  PeerDatabase.memory() : super.forTesting(NativeDatabase.memory());

  PeerDatabase.file(File file, {super.prepareSources})
    : super.forTesting(NativeDatabase(file));
}
