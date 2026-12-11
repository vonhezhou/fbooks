import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/annotation_difference_migration.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/domain/reading/content_difference.dart';
import 'package:fbooks/features/reader/presentation/reader_workspace_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AnnotationDifferencesPage extends ConsumerStatefulWidget {
  const AnnotationDifferencesPage({
    super.key,
    required this.publication,
    required this.sourceVersion,
  });
  final Publication publication;
  final PublicationVersion sourceVersion;
  @override
  ConsumerState<AnnotationDifferencesPage> createState() =>
      _AnnotationDifferencesPageState();
}

class _AnnotationDifferencesPageState
    extends ConsumerState<AnnotationDifferencesPage> {
  AnnotationDifferencePlan? _plan;
  bool _cancelled = false;
  bool _busy = true;
  bool _saving = false;
  bool _failed = false;
  bool _undone = false;
  int _completed = 0;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _cancelled = true;
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _plan = null;
      _busy = true;
      _failed = false;
      _cancelled = false;
      _undone = false;
      _completed = 0;
      _total = 0;
    });
    try {
      final migration = ref.read(annotationDifferenceMigrationProvider);
      final plan = await migration.prepare(
        publicationId: widget.publication.id,
        sourceVersionId: widget.sourceVersion.id,
        isCancelled: () => _cancelled || !mounted,
        onProgress: (completed, total) {
          if (!mounted || _cancelled) return;
          setState(() {
            _completed = completed;
            _total = total;
          });
        },
      );
      if (_cancelled || !mounted) return;
      setState(() => _saving = true);
      await migration.applyUnchanged(plan, isCancelled: () => !mounted);
      ref.invalidate(readingAnnotationsProvider(widget.publication.id));
      if (mounted) setState(() => _plan = plan);
    } on ContentDifferenceCancelled {
      // 取消只结束当前分析；服务负责释放原件与固定输入。
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _saving = false;
        });
      }
    }
  }

  Future<void> _undo() async {
    final plan = _plan;
    if (plan == null) return;
    setState(() {
      _busy = true;
      _saving = true;
      _failed = false;
    });
    try {
      await ref.read(annotationDifferenceMigrationProvider).undoUnchanged(plan);
      ref.invalidate(readingAnnotationsProvider(widget.publication.id));
      if (mounted) setState(() => _undone = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _saving = false;
        });
      }
    }
  }

  Future<void> _openReader() async {
    final publication = await ref
        .read(publicationRepositoryProvider)
        .findById(widget.publication.id);
    if (mounted && publication != null) {
      await openReaderWorkspace(context, publication);
      if (mounted) await _start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final plan = _plan;
    int count(AnnotationDifferenceState state) =>
        plan?.entries.where((e) => e.state == state).length ?? 0;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.annDifferencesTitle)),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.publication.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(l10n.annDifferencesExplanation),
                const SizedBox(height: 16),
                if (_busy) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(
                    _saving
                        ? l10n.annDifferencesSaving
                        : l10n.annDifferencesProgress(_completed, _total),
                  ),
                  if (!_saving)
                    TextButton(
                      key: const Key('annotation-differences-cancel'),
                      onPressed: _cancelled
                          ? null
                          : () => setState(() => _cancelled = true),
                      child: Text(l10n.cancel),
                    ),
                ],
                if (!_busy && _cancelled) Text(l10n.annDifferencesCancelled),
                if (_failed) ...[
                  Text(l10n.versionOperationFailed),
                  TextButton(
                    onPressed: _busy ? null : _start,
                    child: Text(l10n.retry),
                  ),
                ],
                if (plan != null && !_busy) ...[
                  if (_undone)
                    Text(l10n.annDifferencesUndone)
                  else
                    Text(
                      l10n.annDifferencesSummary(
                        count(AnnotationDifferenceState.unchanged),
                        count(AnnotationDifferenceState.alreadyValid),
                        count(AnnotationDifferenceState.needsConfirmation),
                        count(AnnotationDifferenceState.unlocatable),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (plan.entries.isEmpty) Text(l10n.annDifferencesNone),
                  if (plan.automatic.isNotEmpty && !_undone)
                    OutlinedButton(
                      key: const Key('annotation-differences-undo'),
                      onPressed: _undo,
                      child: Text(l10n.annDifferencesUndo),
                    ),
                  const SizedBox(height: 12),
                  Text(l10n.annDifferencesManualHelp),
                  TextButton(
                    onPressed: _openReader,
                    child: Text(l10n.annDifferencesOpenReader),
                  ),
                  for (final entry in plan.entries)
                    _Entry(entry: entry, undone: _undone),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({required this.entry, required this.undone});
  final AnnotationDifferenceEntry entry;
  final bool undone;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = switch (entry.state) {
      AnnotationDifferenceState.unchanged =>
        undone ? l10n.annotationPending : l10n.annDifferencesRestored,
      AnnotationDifferenceState.alreadyValid => l10n.annotationValid,
      AnnotationDifferenceState.needsConfirmation => l10n.annotationPending,
      AnnotationDifferenceState.unlocatable => l10n.annotationUnlocatable,
    };
    final reason = switch (entry.reason) {
      AnnotationDifferenceReason.originalUnavailable =>
        l10n.versionOriginalMissing,
      AnnotationDifferenceReason.originalUnverified =>
        l10n.annotationPendingDescription,
      AnnotationDifferenceReason.chapterAmbiguous =>
        l10n.annDifferencesChapterAmbiguous,
      AnnotationDifferenceReason.changedOrAmbiguous =>
        l10n.annDifferencesChanged,
      AnnotationDifferenceReason.calculationBudget => l10n.annDifferencesBudget,
      AnnotationDifferenceReason.rangeOrderChanged => l10n.annDifferencesOrder,
      AnnotationDifferenceReason.previousDecision =>
        l10n.annDifferencesPreviousDecision,
      null => null,
    };
    return Card(
      key: ValueKey('annotation-difference-${entry.original.id}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (reason != null) Text(reason),
            const SizedBox(height: 12),
            Text(l10n.annotationOriginalQuote),
            SelectableText(entry.original.quote),
            if (entry.sourceQuote != null &&
                entry.sourceQuote != entry.original.quote) ...[
              const SizedBox(height: 12),
              Text(l10n.annDifferencesSourceQuote),
              SelectableText(entry.sourceQuote!),
            ],
            if (entry.preview != null) ...[
              const SizedBox(height: 12),
              Text(l10n.annotationTargetQuote),
              SelectableText(entry.preview!.binding.quote),
            ],
            if (entry.targetContext != null) ...[
              const SizedBox(height: 12),
              Text(l10n.annDifferencesCurrentContext),
              SelectableText(entry.targetContext!),
              if (entry.contextTruncated) Text(l10n.annDifferencesTruncated),
            ],
            if (entry.original.note.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(entry.original.note),
            ],
          ],
        ),
      ),
    );
  }
}
