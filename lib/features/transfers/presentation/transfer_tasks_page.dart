import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';
import 'package:fbooks/features/library/presentation/wifi_transfer_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> showTransferTasks(BuildContext context, {int initialIndex = 0}) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TransferTasksPage(initialIndex: initialIndex),
      ),
    );

class TransferTasksButton extends ConsumerWidget {
  const TransferTasksButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks =
        ref.watch(transferTasksStateProvider).asData?.value ??
        ref.watch(transferTasksProvider).tasks;
    final active = tasks.where((task) => task.stage.active).length;
    final running =
        ref.watch(wifiTransferStateProvider).asData?.value.running ?? false;
    return IconButton(
      tooltip: AppLocalizations.of(context).transferTasks,
      onPressed: () => showTransferTasks(context),
      icon: Badge(
        isLabelVisible: active > 0 || running,
        label: Text(active > 0 ? '$active' : '•'),
        child: const Icon(Icons.sync_alt),
      ),
    );
  }
}

class TransferTasksPage extends ConsumerStatefulWidget {
  const TransferTasksPage({super.key, this.initialIndex = 0});
  final int initialIndex;
  @override
  ConsumerState<TransferTasksPage> createState() => _TransferTasksPageState();
}

class _TransferTasksPageState extends ConsumerState<TransferTasksPage> {
  late int _tab = widget.initialIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final service = ref.watch(transferTasksProvider);
    final all =
        ref.watch(transferTasksStateProvider).asData?.value ?? service.tasks;
    final visible = all
        .where(
          (task) =>
              _tab == 0 ||
              task.kind ==
                  (_tab == 1 ? TransferKind.download : TransferKind.wifi),
        )
        .toList();
    final items = [
      ...visible.where((task) => task.stage.active),
      ...visible.where((task) => task.stage == TransferStage.failed),
      ...visible.where(
        (task) => !task.stage.active && task.stage != TransferStage.failed,
      ),
    ];
    final running =
        ref.watch(wifiTransferStateProvider).asData?.value.running ?? false;
    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialIndex,
      child: Scaffold(
        appBar: fbooksAppBar(
          title: Text(l10n.transferTasks),
          leading: const BackButton(),
          actions: [
            IconButton(
              tooltip: l10n.transferClearFinished,
              icon: const Icon(Icons.done_all),
              onPressed: () => service.clearFinished(includeWifi: !running),
            ),
          ],
        ),
        body: Column(
          children: [
            TabBar(
              onTap: (index) => setState(() => _tab = index),
              tabs: [
                Tab(text: l10n.transferAll),
                Tab(text: l10n.transferDownloads),
                Tab(text: l10n.wifiTransferTitle),
              ],
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Wrap(
                                spacing: 16,
                                children: [
                                  Text(
                                    '${l10n.transferCompleted}: ${visible.where((task) => task.stage.successful).length} / ${visible.length}',
                                  ),
                                  if (visible.any(
                                    (task) =>
                                        task.stage == TransferStage.failed,
                                  ))
                                    Text(
                                      '${l10n.transferFailed}: ${visible.where((task) => task.stage == TransferStage.failed).length}',
                                    ),
                                ],
                              ),
                            ),
                            if (_tab != 1) const _WifiReceiver(),
                            if (items.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(32),
                                child: Text(l10n.transferEmpty),
                              ),
                          ],
                        );
                      }
                      return _TaskTile(task: items[index - 1]);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WifiReceiver extends ConsumerWidget {
  const _WifiReceiver();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receiver = ref.watch(wifiTransferProvider);
    final state =
        ref.watch(wifiTransferStateProvider).asData?.value ?? receiver.state;
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.wifiTransferTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (state.running) ...[
              SelectableText(state.url.toString()),
              SelectableText('${l10n.wifiConnectionCode}: ${state.code}'),
              Text(l10n.wifiTransferRunning),
              Text(l10n.wifiTransferSecurity),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.copy),
                    label: Text(l10n.wifiCopyAddress),
                    onPressed: () => Clipboard.setData(
                      ClipboardData(text: state.url.toString()),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      try {
                        await receiver.stop();
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.wifiTransferError)),
                          );
                        }
                      }
                    },
                    child: Text(l10n.wifiStopTransfer),
                  ),
                ],
              ),
            ] else ...[
              Text(l10n.wifiTransferHelp),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  icon: const Icon(Icons.wifi),
                  label: Text(l10n.wifiStartTransfer),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const WifiTransferDialog(),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TaskTile extends ConsumerWidget {
  const _TaskTile({required this.task});
  final TransferTask task;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(transferTasksProvider);
    final l10n = AppLocalizations.of(context);
    final status = switch (task.stage) {
      TransferStage.waiting =>
        task.kind == TransferKind.wifi
            ? l10n.transferWaitingUpload
            : l10n.transferWaiting,
      TransferStage.transferring =>
        task.kind == TransferKind.wifi
            ? l10n.transferReceiving
            : l10n.urlImportDownloading,
      TransferStage.waitingImport => l10n.transferWaitingImport,
      TransferStage.importing => l10n.importingBooks,
      TransferStage.completed => l10n.transferCompleted,
      TransferStage.duplicate => l10n.transferDuplicate,
      TransferStage.failed => l10n.transferFailed,
      TransferStage.cancelled => l10n.transferCancelled,
      TransferStage.skipped => l10n.transferSkipped,
    };
    final progress =
        task.fraction ??
        (task.totalBytes == null || task.totalBytes == 0
            ? null
            : (task.receivedBytes / task.totalBytes!).clamp(0.0, 1.0));
    return Card(
      key: ValueKey('transfer-${task.id}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(task.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              '${task.kind == TransferKind.wifi ? l10n.wifiTransferTitle : l10n.transferDownloads} · $status',
            ),
            if (task.stage == TransferStage.transferring ||
                task.stage == TransferStage.importing) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: task.stage == TransferStage.importing ? null : progress,
              ),
              if (task.stage == TransferStage.transferring && progress != null)
                Text('${(progress * 100).toStringAsFixed(0)}%'),
            ],
            if (task.stage == TransferStage.failed)
              Text(
                task.error == 'space'
                    ? l10n.transferStorageLow
                    : task.error == 'storage'
                    ? l10n.transferStorageUnavailable
                    : task.kind == TransferKind.wifi
                    ? task.error == 'import'
                          ? l10n.transferImportFailureHelp
                          : l10n.transferUploadFailureHelp
                    : l10n.transferFailureHelp,
              ),
            Wrap(
              spacing: 8,
              children: [
                if (service.canCancel(task.id))
                  TextButton(
                    onPressed: () => service.cancel(task.id),
                    child: Text(l10n.cancel),
                  ),
                if (service.canRetry(task.id))
                  TextButton(
                    onPressed: () => _action(context, service.retry(task.id)),
                    child: Text(l10n.retry),
                  ),
                if (service.canSkip(task.id))
                  TextButton(
                    onPressed: () => _action(context, service.skip(task.id)),
                    child: Text(l10n.transferSkip),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _action(BuildContext context, Future<void> action) async {
    try {
      await action;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).transferFailureHelp),
          ),
        );
      }
    }
  }
}
