import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _wifiAddresses = FutureProvider.autoDispose<List<WifiTransferAddress>>(
  (ref) => ref.watch(wifiTransferProvider).addresses(),
);

class WifiTransferButton extends ConsumerWidget {
  const WifiTransferButton({super.key, this.onlyWhenRunning = false});
  final bool onlyWhenRunning;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running =
        ref.watch(wifiTransferStateProvider).asData?.value.running ?? false;
    if (onlyWhenRunning && !running) return const SizedBox.shrink();
    return IconButton(
      tooltip: running
          ? AppLocalizations.of(context).wifiTransferRunning
          : AppLocalizations.of(context).wifiTransferTitle,
      icon: Icon(running ? Icons.wifi_tethering : Icons.wifi),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (_) => const WifiTransferDialog(),
      ),
    );
  }
}

class WifiTransferDialog extends ConsumerStatefulWidget {
  const WifiTransferDialog({super.key});
  @override
  ConsumerState<WifiTransferDialog> createState() => _WifiTransferDialogState();
}

class _WifiTransferDialogState extends ConsumerState<WifiTransferDialog> {
  String? _selected;
  bool _working = false;
  Object? _error;
  Future<void> _run(Future<void> Function() operation) async {
    if (_working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await operation();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final transfer = ref.watch(wifiTransferProvider);
    final state =
        ref.watch(wifiTransferStateProvider).asData?.value ?? transfer.state;
    final addresses = ref.watch(_wifiAddresses);
    final choices = addresses.asData?.value ?? const <WifiTransferAddress>[];
    final selected =
        choices.where((a) => a.address == _selected).firstOrNull ??
        choices.firstOrNull;
    final l10n = AppLocalizations.of(context);
    final error = _error ?? state.error ?? addresses.error;
    return FbooksDialog(
      title: Text(l10n.wifiTransferTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.wifiTransferHelp),
          const SizedBox(height: 16),
          if (state.running) ...[
            SelectableText(
              state.url.toString(),
              key: const Key('wifi-transfer-address'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            TextButton.icon(
              onPressed: () =>
                  Clipboard.setData(ClipboardData(text: state.url.toString())),
              icon: const Icon(Icons.copy),
              label: Text(l10n.wifiCopyAddress),
            ),
            Text(l10n.wifiConnectionCode),
            SelectableText(
              state.code!,
              key: const Key('wifi-transfer-code'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(l10n.wifiTransferRunning),
          ] else ...[
            if (addresses.isLoading) const LinearProgressIndicator(),
            if (choices.isEmpty && !addresses.isLoading)
              Text(l10n.wifiNoAddress),
            if (choices.isNotEmpty)
              DropdownButtonFormField<String>(
                key: ValueKey(selected?.address),
                initialValue: selected?.address,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.wifiNetworkAddress),
                items: [
                  for (final address in choices)
                    DropdownMenuItem(
                      value: address.address,
                      child: Text(
                        '${address.address} · ${address.name}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _working
                    ? null
                    : (value) => setState(() => _selected = value),
              ),
            TextButton.icon(
              onPressed: _working ? null : () => ref.invalidate(_wifiAddresses),
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ],
          if (state.fileName != null) ...[
            const SizedBox(height: 12),
            Text(state.fileName!),
            LinearProgressIndicator(
              value: state.totalBytes == null || state.totalBytes == 0
                  ? null
                  : (state.receivedBytes / state.totalBytes!).clamp(0, 1),
            ),
            Text(
              '${(state.receivedBytes / (1024 * 1024)).toStringAsFixed(1)} MiB',
            ),
          ],
          if (state.pendingCount > 0) ...[
            const SizedBox(height: 12),
            Text(l10n.wifiPendingFiles(state.pendingCount)),
            Text(l10n.wifiQueueHelp),
            TextButton(
              onPressed: _working ? null : () => _run(transfer.retryPending),
              child: Text(l10n.retry),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              '${l10n.wifiTransferError}\n$error',
              key: const Key('wifi-transfer-error'),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
        FilledButton(
          onPressed: _working || !state.running && selected == null
              ? null
              : () => _run(
                  state.running
                      ? transfer.stop
                      : () => transfer.start(selected!),
                ),
          child: Text(
            state.running ? l10n.wifiStopTransfer : l10n.wifiStartTransfer,
          ),
        ),
      ],
    );
  }
}
