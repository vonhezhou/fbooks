import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/statistics/reading_statistics.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String formatReadingDuration(Duration value) {
  final hours = value.inHours;
  final minutes = (value.inMinutes % 60).toString().padLeft(2, '0');
  final seconds = (value.inSeconds % 60).toString().padLeft(2, '0');
  return hours > 0
      ? '$hours:$minutes:$seconds'
      : '${value.inMinutes.toString().padLeft(2, '0')}:$seconds';
}

Future<void> showReadingStatistics(
  BuildContext context, {
  String? publicationId,
  Widget? sessionControls,
  ReadingSessionRecord? Function()? currentSession,
}) => showDialog<void>(
  context: context,
  builder: (_) => ReadingStatisticsDialog(
    publicationId: publicationId,
    sessionControls: sessionControls,
    currentSession: currentSession,
  ),
);

class ReadingStatisticsTile extends StatelessWidget {
  const ReadingStatisticsTile({super.key});
  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.timer_outlined),
    title: Text(AppLocalizations.of(context).readingStatistics),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => showReadingStatistics(context),
  );
}

class ReadingStatisticsDialog extends ConsumerWidget {
  const ReadingStatisticsDialog({
    super.key,
    this.publicationId,
    this.sessionControls,
    this.currentSession,
  });
  final Widget? sessionControls;
  final String? publicationId;
  final ReadingSessionRecord? Function()? currentSession;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final sessions = ref.watch(readingSessionsProvider);
    final books = ref.watch(libraryPublicationsProvider).asData?.value ?? [];
    final titles = {for (final book in books) book.id: book.title};
    final writer = ref.watch(readingStatisticsWriterProvider);
    final pending =
        ref.watch(readingStatisticsWriteErrorsProvider).asData?.value ??
        writer.hasFailures;
    final current = currentSession?.call();
    // 计时中也会写入快照，累计使用实时值，历史只列其他会话。
    final history = (sessions.asData?.value ?? <ReadingSessionRecord>[])
        .where(
          (record) =>
              record.id != current?.id &&
              (publicationId == null || record.publicationId == publicationId),
        )
        .toList();
    final duration = history.fold<int>(
      current?.durationMs ?? 0,
      (sum, record) => sum + record.durationMs,
    );
    final pages = history.fold<int>(
      current?.pagesRead ?? 0,
      (sum, record) => sum + record.pagesRead,
    );
    final estimate = (current ?? history.firstOrNull)?.estimatedRemaining;
    final theme = Theme.of(context);
    final material = MaterialLocalizations.of(context);
    final title = titles[publicationId];
    return FbooksDialog(
      title: Text(l10n.readingStatistics),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(
              title,
              style: theme.textTheme.titleMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
          ],
          if (sessionControls != null) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: sessionControls,
            ),
            const SizedBox(height: 16),
          ],
          if (pending) ...[
            Text(l10n.readingStatsSavePending),
            TextButton(onPressed: writer.flush, child: Text(l10n.retry)),
          ],
          if (sessions.isLoading) const LinearProgressIndicator(),
          if (sessions.hasError)
            TextButton(
              onPressed: () => ref.invalidate(readingSessionsProvider),
              child: Text(l10n.retry),
            ),
          if (sessions.hasValue) ...[
            Text(
              l10n.readingStatsTotals(
                formatReadingDuration(Duration(milliseconds: duration)),
                pages,
              ),
              style: theme.textTheme.titleMedium,
            ),
            if (publicationId != null) ...[
              const SizedBox(height: 4),
              Text(
                estimate == null
                    ? l10n.readingEstimateUnavailable
                    : l10n.readingEstimatedRemaining(
                        formatReadingDuration(estimate),
                      ),
              ),
            ],
          ],
          const Divider(height: 28),
          const _TimerSettingsSection(),
          const Divider(height: 28),
          if (sessions.hasValue) ...[
            Text(l10n.readingStatsHistory, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (history.isEmpty) Text(l10n.readingStatsEmpty),
            for (final record in history)
              Builder(
                builder: (context) {
                  final date = record.startedAt.toLocal();
                  final timestamp =
                      '${material.formatCompactDate(date)}  ${material.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
                  final time = formatReadingDuration(
                    Duration(milliseconds: record.durationMs),
                  );
                  if (publicationId != null) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        children: [
                          Text(timestamp),
                          Text(time, style: theme.textTheme.titleSmall),
                        ],
                      ),
                    );
                  }
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      titles[record.publicationId] ?? l10n.readingStatistics,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(timestamp),
                    trailing: Text(time),
                    onTap: () => showReadingStatistics(
                      context,
                      publicationId: record.publicationId,
                    ),
                  );
                },
              ),
          ],
        ],
      ),
    );
  }
}

class _TimerSettingsSection extends ConsumerStatefulWidget {
  const _TimerSettingsSection();

  @override
  ConsumerState<_TimerSettingsSection> createState() =>
      _TimerSettingsSectionState();
}

class _TimerSettingsSectionState extends ConsumerState<_TimerSettingsSection> {
  bool _expanded = false;
  bool _busy = false;
  String? _error;
  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = AppLocalizations.of(context).readingStatsOperationFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveIdleTimeout(int? minutes) async {
    if (minutes == null) return;
    await _run(() async {
      final container = ProviderScope.containerOf(context, listen: false);
      final repository = ref.read(
        readingStatisticsPreferencesRepositoryProvider,
      );
      await repository.save(ReadingStatisticsPreferences(idleMinutes: minutes));
      container.invalidate(readingStatisticsPreferencesProvider);
    });
  }

  Future<void> _clear() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => FbooksDialog(
        destructive: true,
        title: Text(l10n.readingStatsClear),
        content: Text(l10n.readingStatsClearConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            key: const Key('reading-statistics-clear-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.readingStatsClear),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      final repository = ref.read(readingStatisticsRepositoryProvider);
      final writer = ref.read(readingStatisticsWriterProvider);
      await repository.clear();
      await writer.flush();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preferences = ref.watch(readingStatisticsPreferencesProvider);
    final minutes = preferences.asData?.value.idleMinutes;
    final options = <int>{1, 2, 5, 10, 15, 30, 60, ?minutes}.toList()..sort();
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_busy,
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        onExpansionChanged: (expanded) => setState(() => _expanded = expanded),
        title: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(l10n.readingTimerSettings, style: theme.textTheme.titleMedium),
            if (!_expanded && minutes != null)
              Text(
                l10n.readingIdleSummary(minutes),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        children: [
          if (minutes != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(l10n.readingIdleTimeout),
                  Semantics(
                    label: l10n.readingIdleTimeout,
                    child: DropdownButton<int>(
                      key: const Key('reading-idle-timeout'),
                      value: minutes,
                      underline: const SizedBox.shrink(),
                      icon: const Icon(Icons.expand_more),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                      items: [
                        for (final value in options)
                          DropdownMenuItem(
                            value: value,
                            child: Text(l10n.readingIdleMinutes(value)),
                          ),
                      ],
                      onChanged: _busy ? null : _saveIdleTimeout,
                    ),
                  ),
                ],
              ),
            ),
          if (preferences.hasError)
            TextButton(
              onPressed: () =>
                  ref.invalidate(readingStatisticsPreferencesProvider),
              child: Text(l10n.readerPreferencesRetry),
            ),
          const SizedBox(height: 4),
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            title: Text(
              l10n.readingStatsRules,
              style: theme.textTheme.bodyMedium,
            ),
            children: [
              Text(
                l10n.readingStatsPolicy,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (_busy) const LinearProgressIndicator(),
          TextButton(
            key: const Key('reading-statistics-clear'),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            onPressed: _busy ? null : _clear,
            child: Text(l10n.readingStatsClear),
          ),
        ],
      ),
    );
  }
}
