import 'dart:async';

import 'package:drift/drift.dart';

/// 放在底层连接打开之后：迁移失败不能污染 Drift 缓存的连接打开 Future。
class SourcePreparationGate extends QueryInterceptor {
  Future<void> Function()? prepare;
  Future<void>? _pending;
  bool _ready = false;

  @override
  Future<bool> ensureOpen(
    QueryExecutor executor,
    QueryExecutorUser user,
  ) async {
    if (prepare == null || _ready || Zone.current[this] == true) {
      return executor.ensureOpen(user);
    }
    final opened = await runZoned(
      () => executor.ensureOpen(user),
      zoneValues: {this: true},
    );
    await _ensurePrepared();
    return opened;
  }

  Future<void> _ensurePrepared() {
    if (prepare == null || _ready) return Future.value();
    return _pending ??= _prepareOnce();
  }

  Future<void> _prepareOnce() async {
    try {
      await runZoned(prepare!, zoneValues: {this: true});
      _ready = true;
    } finally {
      _pending = null;
    }
  }

  /// 恢复可能提交旧来源；迁移结束前，其它查询与观察流不得读取这些记录。
  Future<T> duringRestore<T>(Future<T> Function() restore) async {
    if (prepare == null || Zone.current[this] == true) return restore();
    await _ensurePrepared();
    while (_pending != null) {
      await _pending;
    }
    _ready = false;
    late T result;
    Object? restoreError;
    StackTrace? restoreStack;
    final operation = runZoned(() async {
      try {
        result = await restore();
      } catch (error, stack) {
        restoreError = error;
        restoreStack = stack;
      }
      // 即便恢复报告失败，也可能已提交元数据；先恢复安全不变量再放行查询。
      await prepare!();
      _ready = true;
    }, zoneValues: {this: true});
    _pending = operation;
    try {
      await operation;
    } finally {
      _pending = null;
    }
    if (restoreError != null) {
      Error.throwWithStackTrace(restoreError!, restoreStack!);
    }
    return result;
  }
}
