import 'dart:async';

import 'package:fbooks/application/library/publication_import_coordinator.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';

/// Wi-Fi 导入不操作导航，不等待界面关闭；仍与其他导入共用串行提交边界。
class WifiImportWorker {
  WifiImportWorker({
    required this.transfer,
    required this.opener,
    required this.coordinator,
    required this.tasks,
  });
  final WifiTransfer transfer;
  final OpenSystemPublications opener;
  final PublicationImportCoordinator coordinator;
  final TransferTasks tasks;
  StreamSubscription<void>? _subscription;
  Future<void>? _work;
  bool _pending = false;
  bool _closed = false;

  void start() {
    _subscription ??= transfer.changes.listen((_) => unawaited(drain()));
    unawaited(drain());
  }

  Future<void> drain() {
    if (_closed) return Future.value();
    _pending = true;
    return _work ??= _drain().whenComplete(() {
      _work = null;
      if (_pending && !_closed) unawaited(drain());
    });
  }

  Future<void> _drain() async {
    try {
      while (_pending && !_closed) {
        _pending = false;
        for (final request in await transfer.takePending()) {
          await coordinator.run(() async {
            final id = request.transferId;
            try {
              if (id != null) tasks.update(id, TransferStage.importing);
              final result = await opener.open(request);
              if (result == null ||
                  (result.summary.imported.isEmpty &&
                      result.summary.duplicates.isEmpty)) {
                throw const FormatException('Unable to import Wi-Fi file');
              }
              await transfer.finish(request.id);
              if (id != null) {
                tasks.update(
                  id,
                  result.summary.imported.isEmpty
                      ? TransferStage.duplicate
                      : TransferStage.completed,
                );
              }
            } catch (_) {
              try {
                await transfer.finish(request.id, succeeded: false);
              } catch (_) {
                // 原收件服务记录错误；已落盘批次继续遵循其恢复日志。
              }
              if (id != null) {
                tasks.update(id, TransferStage.failed, error: 'import');
              }
            }
          });
        }
      }
    } catch (_) {
      // 收件目录暂不可用时允许下一次通知／手动重试重新初始化。
    }
  }

  Future<void> close() async {
    _closed = true;
    await _subscription?.cancel();
    await _work;
  }
}
