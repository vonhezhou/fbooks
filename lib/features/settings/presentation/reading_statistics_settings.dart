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
}) => showDialog<void>(
  context: context,
  builder: (_) => ReadingStatisticsDialog(
    publicationId: publicationId,
    sessionControls: sessionControls,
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

class ReadingStatisticsDialog extends ConsumerStatefulWidget {
  const ReadingStatisticsDialog({
    super.key,
    this.publicationId,
    this.sessionControls,
  });
  final Widget? sessionControls;
  final String? publicationId;
  @override
  ConsumerState<ReadingStatisticsDialog> createState() =>
      _ReadingStatisticsDialogState();
}

class _ReadingStatisticsDialogState
    extends ConsumerState<ReadingStatisticsDialog> {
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
    final sessions = ref.watch(readingSessionsProvider);
    final books = ref.watch(libraryPublicationsProvider).asData?.value ?? [];
    final titles = {for (final book in books) book.id: book.title};
    final writer = ref.watch(readingStatisticsWriterProvider);
    final pending =
        ref.watch(readingStatisticsWriteErrorsProvider).asData?.value ??
        writer.hasFailures;
    final records = (sessions.asData?.value ?? <ReadingSessionRecord>[])
        .where(
          (record) =>
              widget.publicationId == null ||
              record.publicationId == widget.publicationId,
        )
        .toList();
    final duration = records.fold<int>(
      0,
      (sum, record) => sum + record.durationMs,
    );
    final pages = records.fold<int>(0, (sum, record) => sum + record.pagesRead);
    final minutes = preferences.asData?.value.idleMinutes;
    final options = <int>{1, 2, 5, 10, 15, 30, 60, ?minutes}.toList()..sort();
    final estimate = records.isEmpty ? null : records.first.estimatedRemaining;
    final material = MaterialLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: FbooksDialog(
        canClose: !_busy,
        title: Text(l10n.readingStatistics),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.sessionControls != null) widget.sessionControls!,
            if (widget.publicationId != null &&
                titles[widget.publicationId] != null)
              Text(
                titles[widget.publicationId]!,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            if (minutes != null)
              InputDecorator(
                decoration: InputDecoration(labelText: l10n.readingIdleTimeout),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    key: const Key('reading-idle-timeout'),
                    value: minutes,
                    isExpanded: true,
                    items: [
                      for (final value in options)
                        DropdownMenuItem(
                          value: value,
                          child: Text(l10n.readingIdleMinutes(value)),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) => _run(() async {
                            final container = ProviderScope.containerOf(
                              context,
                              listen: false,
                            );
                            final repository = ref.read(
                              readingStatisticsPreferencesRepositoryProvider,
                            );
                            await repository.save(
                              ReadingStatisticsPreferences(idleMinutes: value!),
                            );
                            container.invalidate(
                              readingStatisticsPreferencesProvider,
                            );
                          }),
                  ),
                ),
              ),
            if (preferences.hasError)
              TextButton(
                onPressed: () =>
                    ref.invalidate(readingStatisticsPreferencesProvider),
                child: Text(l10n.readerPreferencesRetry),
              ),
            const SizedBox(height: 12),
            Text(l10n.readingStatsPolicy),
            const SizedBox(height: 16),
            if (sessions.isLoading) const LinearProgressIndicator(),
            if (sessions.hasError)
              TextButton(
                onPressed: () => ref.invalidate(readingSessionsProvider),
                child: Text(l10n.retry),
              ),
            Text(
              l10n.readingStatsTotals(
                formatReadingDuration(Duration(milliseconds: duration)),
                pages,
              ),
            ),
            if (widget.publicationId != null)
              Text(
                estimate == null
                    ? l10n.readingEstimateUnavailable
                    : l10n.readingEstimatedRemaining(
                        formatReadingDuration(estimate),
                      ),
              ),
            if (records.isEmpty && !sessions.isLoading)
              Text(l10n.readingStatsEmpty),
            for (final record in records)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  titles[record.publicationId] ?? l10n.readingStatistics,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${material.formatCompactDate(record.startedAt.toLocal())} ${material.formatTimeOfDay(TimeOfDay.fromDateTime(record.startedAt.toLocal()))}',
                ),
                trailing: Text(
                  formatReadingDuration(
                    Duration(milliseconds: record.durationMs),
                  ),
                ),
                onTap: widget.publicationId == null
                    ? () => showReadingStatistics(
                        context,
                        publicationId: record.publicationId,
                      )
                    : null,
              ),
            if (pending) ...[
              Text(l10n.readingStatsSavePending),
              TextButton(
                onPressed: _busy ? null : () => _run(writer.flush),
                child: Text(l10n.retry),
              ),
            ],
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_busy) const LinearProgressIndicator(),
            TextButton(
              key: const Key('reading-statistics-clear'),
              onPressed: _busy ? null : _clear,
              child: Text(l10n.readingStatsClear),
            ),
          ],
        ),
      ),
    );
  }
}
