import 'dart:async';

import 'package:uuid/uuid.dart';

enum TransferKind { download, wifi }

enum TransferStage {
  waiting,
  transferring,
  waitingImport,
  importing,
  completed,
  duplicate,
  failed,
  cancelled,
  skipped;

  bool get active => switch (this) {
    waiting || transferring || waitingImport || importing => true,
    _ => false,
  };
  bool get successful => this == completed || this == duplicate;
}

class TransferTask {
  const TransferTask({
    required this.id,
    required this.title,
    required this.kind,
    this.stage = TransferStage.waiting,
    this.receivedBytes = 0,
    this.totalBytes,
    this.fraction,
    this.batchId,
    this.error,
  });

  final String id;
  final String title;
  final TransferKind kind;
  final TransferStage stage;
  final int receivedBytes;
  final int? totalBytes;
  final double? fraction;
  final String? batchId;
  // 仅保存安全的错误分类，不存 URL、凭据或响应正文。
  final String? error;
}

/// 本机会话内的传输状态；持久化收件与业务提交仍由原服务负责。
class TransferTasks {
  final _tasks = <String, TransferTask>{};
  final _cancel = <String, void Function()>{};
  final _retry = <String, Future<void> Function()>{};
  final _skip = <String, Future<void> Function()>{};
  final _actions = <String>{};
  final _hidden = <String>{};
  final _changes = StreamController<List<TransferTask>>.broadcast(sync: true);
  bool _closed = false;

  List<TransferTask> get tasks => List.unmodifiable(
    _tasks.values.where((task) => !_hidden.contains(task.id)).toList().reversed,
  );
  Stream<List<TransferTask>> get changes => _changes.stream;
  TransferTask? operator [](String id) => _tasks[id];

  String add({
    String? id,
    required String title,
    required TransferKind kind,
    int? totalBytes,
    String? batchId,
    void Function()? cancel,
    Future<void> Function()? retry,
    Future<void> Function()? skip,
  }) {
    final key = id ?? const Uuid().v4();
    _hidden.remove(key);
    _tasks[key] = TransferTask(
      id: key,
      title: title,
      kind: kind,
      totalBytes: totalBytes,
      batchId: batchId,
    );
    if (cancel != null) _cancel[key] = cancel;
    if (retry != null) _retry[key] = retry;
    if (skip != null) _skip[key] = skip;
    _publish();
    return key;
  }

  void update(
    String id,
    TransferStage stage, {
    int? receivedBytes,
    int? totalBytes,
    double? fraction,
    String? error,
  }) {
    final task = _tasks[id];
    if (task == null) return;
    if (stage.active || stage == TransferStage.failed) _hidden.remove(id);
    _tasks[id] = TransferTask(
      id: id,
      title: task.title,
      kind: task.kind,
      stage: stage,
      receivedBytes: receivedBytes ?? task.receivedBytes,
      totalBytes: totalBytes ?? task.totalBytes,
      fraction: fraction,
      batchId: task.batchId,
      error: error,
    );
    _publish();
  }

  // 进入不可撤销的本地提交后不再向用户提供取消，重试时重新绑定。
  void setCancellation(String id, void Function()? callback) {
    if (callback == null) {
      _cancel.remove(id);
    } else if (_tasks.containsKey(id)) {
      _cancel[id] = callback;
    }
  }

  bool canCancel(String id) =>
      (_tasks[id]?.stage.active ?? false) && _cancel.containsKey(id);
  bool canRetry(String id) =>
      _tasks[id]?.stage == TransferStage.failed && _retry.containsKey(id);
  bool canSkip(String id) =>
      _tasks[id]?.stage == TransferStage.failed && _skip.containsKey(id);
  void cancel(String id) {
    if (canCancel(id)) _cancel[id]!();
  }

  Future<void> retry(String id) => _action(id, _retry, canRetry(id));
  Future<void> skip(String id) => _action(id, _skip, canSkip(id));
  Future<void> _action(
    String id,
    Map<String, Future<void> Function()> actions,
    bool allowed,
  ) async {
    if (!allowed || !_actions.add(id)) return;
    try {
      await actions[id]!();
    } finally {
      _actions.remove(id);
    }
  }

  void clearFinished({bool includeWifi = true}) {
    final ids = _tasks.values
        .where(
          (task) => !task.stage.active && task.stage != TransferStage.failed,
        )
        .map((task) => task.id)
        .toList();
    for (final id in ids) {
      // 接收会话内保留已隐藏的结果，浏览器仍需查询入库确认。
      if (!includeWifi && _tasks[id]?.kind == TransferKind.wifi) {
        _hidden.add(id);
        continue;
      }
      _hidden.remove(id);
      _tasks.remove(id);
      _cancel.remove(id);
      _retry.remove(id);
      _skip.remove(id);
    }
    _publish();
  }

  void _publish() {
    if (!_closed) _changes.add(tasks);
  }

  Future<void> close() async {
    _closed = true;
    await _changes.close();
  }
}
