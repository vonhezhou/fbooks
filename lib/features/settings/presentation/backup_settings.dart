import 'dart:async';

import 'package:fbooks/app/logging/app_logging.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/backup/library_backup.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BackupSettingsTile extends ConsumerWidget {
  const BackupSettingsTile({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    leading: const Icon(Icons.inventory_2_outlined),
    title: Text(AppLocalizations.of(context).backupRestore),
    subtitle: Text(
      (ref.watch(pendingBackupRestoresProvider).value ?? 0) > 0
          ? AppLocalizations.of(context).backupSettingsPending
          : AppLocalizations.of(context).backupContents,
    ),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const BackupSettingsDialog(),
    ),
  );
}

class BackupSettingsDialog extends ConsumerStatefulWidget {
  const BackupSettingsDialog({super.key});
  @override
  ConsumerState<BackupSettingsDialog> createState() =>
      _BackupSettingsDialogState();
}

class _BackupSettingsDialogState extends ConsumerState<BackupSettingsDialog> {
  late final LibraryBackup _service;
  bool _busy = false;
  bool _includeBooks = true;
  BackupRestorePlan? _plan;
  String? _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = ref.read(libraryBackupProvider);
  }

  @override
  void dispose() {
    if (!_busy && _plan != null) unawaited(_service.discardPlan(_plan!.id));
    super.dispose();
  }

  Future<void> _run(String message, Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _status = message;
    });
    try {
      await work();
    } catch (error) {
      if (mounted) {
        setState(
          () =>
              _error = AppLocalizations.of(context)
                  .backupFailed(error.toString()),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export(BuildContext anchor) async {
    final box = anchor.findRenderObject() as RenderBox;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    await _run(AppLocalizations.of(context).backupCreating, () async {
      final archive = await _service.create(includeBooks: _includeBooks);
      try {
        final result = await ref
            .read(backupFileExchangeProvider)
            .export(
              archive,
              x: rect.left,
              y: rect.top,
              width: rect.width,
              height: rect.height,
            );
        if (mounted) {
          setState(
            () => _status = switch (result) {
              BackupExportOutcome.saved => AppLocalizations.of(
                context,
              ).backupSaved,
              BackupExportOutcome.shared => AppLocalizations.of(
                context,
              ).backupShared,
              BackupExportOutcome.cancelled => null,
            },
          );
        }
      } finally {
        await _service.discardExport(archive);
      }
    });
  }

  Future<void> _inspect() =>
      _run(AppLocalizations.of(context).backupChecking, () async {
        final archive = await ref.read(backupFileExchangeProvider).pick();
        if (archive == null) {
          if (mounted) setState(() => _status = null);
          return;
        }
        final previous = _plan;
        if (previous != null) {
          await _service.discardPlan(previous.id);
          _plan = null;
        }
        final plan = await _service.inspect(archive);
        if (!mounted) {
          await _service.discardPlan(plan.id);
          return;
        }
        setState(() {
          _plan = plan;
          _status = null;
        });
      });

  Future<void> _refresh() async {
    ref.invalidate(appSettingsProvider);
    ref.invalidate(textReadingPreferencesProvider);
    ref.invalidate(textReadingOverrideProvider);
    ref.invalidate(comicReadingPreferencesProvider);
    ref.invalidate(pdfReadingPreferencesProvider);
    ref.invalidate(comicReadingOverrideProvider);
    ref.invalidate(pdfReadingOverrideProvider);
    ref.invalidate(readerDisplayPreferencesProvider);
    ref.invalidate(readerAssistancePreferencesProvider);
    ref.invalidate(readingStatisticsPreferencesProvider);
    ref.invalidate(readingSessionsProvider);
    ref.invalidate(readerFontsProvider);
    ref.invalidate(readingProgressProvider);
    ref.invalidate(readingBookmarksProvider);
    ref.invalidate(readingAnnotationsProvider);
    ref.invalidate(pendingBackupRestoresProvider);
    final settings = await ref.read(appSettingsProvider.future);
    applyAppLogLevel(settings.logLevel);
  }

  Future<void> _restore() =>
      _run(AppLocalizations.of(context).backupRestoring, () async {
        final result = await _service.restore(_plan!.id);
        _plan = null;
        await _refresh();
        if (mounted) {
          setState(
            () => _status =
                AppLocalizations.of(context)
                    .backupRestored(result.addedBooks, result.keptBooks) +
                (result.settingsPending
                    ? '\n${AppLocalizations.of(context).backupSettingsPending}'
                    : ''),
          );
        }
      });

  Future<void> _retry() =>
      _run(AppLocalizations.of(context).backupRestoring, () async {
        await _service.recover();
        await _refresh();
        if (mounted) {
          setState(
            () => _status = AppLocalizations.of(context).backupRecoveryDone,
          );
        }
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final summary = _plan?.summary;
    final pending = (ref.watch(pendingBackupRestoresProvider).value ?? 0) > 0;
    return PopScope(
      canPop: !_busy,
      child: FbooksDialog(
        canClose: !_busy,
        title: Text(l10n.backupRestore),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.backupContents),
            const SizedBox(height: 12),
            Text(l10n.backupMergePolicy),
            CheckboxListTile(
              key: const Key('backup-include-files'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.backupIncludeBooks),
              value: _includeBooks,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _includeBooks = value!),
            ),
            Builder(
              builder: (anchor) => OutlinedButton.icon(
                key: const Key('backup-export'),
                onPressed: _busy ? null : () => _export(anchor),
                icon: const Icon(Icons.upload_outlined),
                label: Text(l10n.backupExport),
              ),
            ),
            OutlinedButton.icon(
              key: const Key('backup-import'),
              onPressed: _busy ? null : _inspect,
              icon: const Icon(Icons.download_outlined),
              label: Text(l10n.backupChoose),
            ),
            if (summary != null) ...[
              const SizedBox(height: 16),
              Text(
                l10n.backupPreview(
                  summary.publications,
                  summary.bookmarks,
                  summary.annotations,
                  summary.files,
                  summary.missingFiles,
                ),
              ),
              const SizedBox(height: 8),
              Text(l10n.backupRelinkHint),
              FilledButton(
                key: const Key('backup-apply'),
                onPressed: _busy ? null : _restore,
                child: Text(l10n.backupApply),
              ),
            ],
            if (pending) ...[
              const SizedBox(height: 12),
              Text(l10n.backupSettingsPending),
              TextButton(
                key: const Key('backup-retry'),
                onPressed: _busy ? null : _retry,
                child: Text(l10n.retry),
              ),
            ],
            if (_busy)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: LinearProgressIndicator(),
              ),
            if (_status != null) Text(_status!),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    );
  }
}
