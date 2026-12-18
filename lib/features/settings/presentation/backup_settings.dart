import 'dart:async';

import 'package:fbooks/app/logging/app_logging.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/backup/library_backup.dart';
import 'package:fbooks/features/settings/presentation/remote_backup_dialog.dart';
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

  Future<void> _remote() async {
    final plan = await showDialog<BackupRestorePlan>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const RemoteBackupDialog(),
    );
    if (plan == null) return;
    if (!mounted) {
      await _service.discardPlan(plan.id);
      return;
    }
    setState(() {
      _plan = plan;
      _status = null;
      _error = null;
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sectionTitleStyle = theme.textTheme.titleSmall?.copyWith(
      color: colors.onSurface,
      fontWeight: FontWeight.w600,
    );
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
            Text(l10n.backupExportTitle, style: sectionTitleStyle),
            const SizedBox(height: 8),
            Text(l10n.backupContents),
            const SizedBox(height: 12),
            CheckboxListTile(
              key: const Key('backup-include-files'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              controlAffinity: ListTileControlAffinity.leading,
              tileColor: colors.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              title: Text(
                l10n.backupIncludeBooks,
                style: theme.textTheme.bodyMedium,
              ),
              value: _includeBooks,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _includeBooks = value!),
            ),
            const SizedBox(height: 12),
            Builder(
              builder: (anchor) => FilledButton.icon(
                key: const Key('backup-export'),
                onPressed: _busy ? null : () => _export(anchor),
                icon: const Icon(Icons.upload_outlined, size: 20),
                label: Text(l10n.backupExport, textAlign: TextAlign.center),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Divider(),
            ),
            Text(l10n.backupRestoreTitle, style: sectionTitleStyle),
            const SizedBox(height: 8),
            Text(l10n.backupMergePolicy),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('backup-import'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(80, 40),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                side: BorderSide(color: colors.outlineVariant),
              ),
              onPressed: _busy ? null : _inspect,
              icon: const Icon(Icons.download_outlined, size: 20),
              label: Text(l10n.backupChoose, textAlign: TextAlign.center),
            ),
            if (summary == null)
              OutlinedButton.icon(
                key: const Key('backup-remote'),
                onPressed: _busy ? null : _remote,
                icon: const Icon(Icons.cloud_outlined, size: 20),
                label: Text(l10n.remoteBackup),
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
              const SizedBox(height: 16),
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
            if (_error != null || _status != null) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _error != null
                        ? colors.errorContainer
                        : colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _error != null
                            ? Icons.error_outline
                            : _busy
                            ? Icons.info_outline
                            : Icons.check_circle_outline,
                        size: 20,
                        color: _error != null
                            ? colors.onErrorContainer
                            : colors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error ?? _status!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: _error != null
                                ? colors.onErrorContainer
                                : colors.onSurface,
                          ),
                        ),
                      ),
                    ],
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
