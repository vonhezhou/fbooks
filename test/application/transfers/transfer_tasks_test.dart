import 'dart:async';

import 'package:fbooks/application/transfers/transfer_tasks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'clearing history retains active and recoverable failed tasks',
    () async {
      final tasks = TransferTasks();
      addTearDown(tasks.close);
      final waiting = tasks.add(title: 'Waiting', kind: TransferKind.wifi);
      final failed = tasks.add(title: 'Failed', kind: TransferKind.wifi);
      final complete = tasks.add(
        title: 'Complete',
        kind: TransferKind.download,
      );
      tasks.update(failed, TransferStage.failed);
      tasks.update(complete, TransferStage.completed);
      tasks.clearFinished();
      expect(tasks.tasks.map((t) => t.id), containsAll([waiting, failed]));
      expect(tasks[complete], isNull);
    },
  );

  test('repeated retry cannot start two import attempts', () async {
    final tasks = TransferTasks();
    addTearDown(tasks.close);
    final release = Completer<void>();
    var attempts = 0;
    final id = tasks.add(
      title: 'Book',
      kind: TransferKind.wifi,
      retry: () async {
        attempts++;
        await release.future;
      },
    );
    tasks.update(id, TransferStage.failed);
    final first = tasks.retry(id);
    await tasks.retry(id);
    expect(attempts, 1);
    release.complete();
    await first;
  });

  test('only supported actions are exposed for the current stage', () async {
    final tasks = TransferTasks();
    addTearDown(tasks.close);
    var cancelled = false;
    final id = tasks.add(
      title: 'Book',
      kind: TransferKind.download,
      cancel: () => cancelled = true,
      retry: () async {},
    );
    expect(tasks.canCancel(id), isTrue);
    expect(tasks.canRetry(id), isFalse);
    tasks.cancel(id);
    expect(cancelled, isTrue);
    tasks.update(id, TransferStage.failed, error: 'download');
    expect(tasks.canCancel(id), isFalse);
    expect(tasks.canRetry(id), isTrue);
    tasks.update(id, TransferStage.completed);
    expect(tasks.canRetry(id), isFalse);
  });
  test(
    'cleared Wi-Fi results remain queryable until receiver session ends',
    () async {
      final tasks = TransferTasks();
      addTearDown(tasks.close);
      final id = tasks.add(title: 'Book', kind: TransferKind.wifi);
      tasks.update(id, TransferStage.completed);
      tasks.clearFinished(includeWifi: false);
      expect(tasks.tasks, isEmpty);
      expect(tasks[id]!.stage, TransferStage.completed);
      tasks.clearFinished();
      expect(tasks[id], isNull);
    },
  );
}
