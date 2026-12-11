import 'package:fbooks/app/providers.dart';
import 'package:fbooks/features/library/presentation/annotation_differences_page.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PublicationVersionsPage extends ConsumerStatefulWidget {
  const PublicationVersionsPage({super.key, required this.publication});
  final Publication publication;
  @override
  ConsumerState<PublicationVersionsPage> createState() =>
      _PublicationVersionsPageState();
}

typedef _Snapshot = ({
  PublicationVersionHead? head,
  List<PublicationVersion> versions,
});

class _PublicationVersionsPageState
    extends ConsumerState<PublicationVersionsPage> {
  late Future<_Snapshot> _snapshot;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _snapshot = _load();
  }

  Future<_Snapshot> _load() async {
    await ref.read(publicationVersionsProvider).recover();
    final repository = ref.read(publicationVersionRepositoryProvider);
    return (
      head: await repository.head(widget.publication.id),
      versions: await repository.list(widget.publication.id),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(readingProgressProvider(widget.publication.id));
      ref.invalidate(flowReadingSessionProvider(widget.publication.id));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).versionOperationFailed),
          ),
        );
      }
    } finally {
      if (mounted) {
        final refreshed = _load();
        setState(() {
          _snapshot = refreshed;
        });
        try {
          await refreshed;
        } catch (_) {
          // FutureBuilder 显示读取错误，保留真实的部分操作状态。
        }
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  Future<void> _add() async {
    final publication = widget.publication;
    final input =
        publication.format == PublicationFormat.markdown ||
            publication.format == PublicationFormat.html
        ? await ref
              .read(localDocumentFolderPickerProvider)
              .pick(format: publication.format)
        : await ref
              .read(localPublicationPickerProvider)
              .pickReplacement(publication.format);
    if (input == null) return;
    if (!mounted) {
      await input.access?.release();
      return;
    }
    await _run(() async {
      try {
        final service = ref.read(publicationVersionsProvider);
        await service.ensureCurrent(publication.id);
        await service.add(publicationId: publication.id, input: input);
      } finally {
        await input.access?.release();
      }
    });
  }

  Future<void> _clear(List<PublicationVersion> versions, int generation) async {
    final l10n = AppLocalizations.of(context);
    final size = _size(versions.fold<int>(0, (sum, v) => sum + v.byteLength));
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => FbooksDialog(
        destructive: true,
        title: Text(l10n.versionClearOriginals),
        content: Text(l10n.versionCleanupMessage(versions.length, size)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.versionClearOriginals),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    await _run(() async {
      final service = ref.read(publicationVersionsProvider);
      for (final version in versions) {
        await service.clearOriginal(
          widget.publication.id,
          version.id,
          generation,
        );
      }
    });
  }

  Future<void> _select(PublicationVersion version, int generation) async {
    final l10n = AppLocalizations.of(context);
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => FbooksDialog(
        title: Text(l10n.versionUseOriginal),
        content: Text(l10n.versionSwitchMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.versionUseOriginal),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) {
      await _run(
        () => ref
            .read(publicationVersionsProvider)
            .select(widget.publication.id, version.id, generation),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.publicationVersions)),
      body: FutureBuilder<_Snapshot>(
        future: _snapshot,
        builder: (context, value) {
          if (value.hasError) {
            return Center(
              child: TextButton(
                onPressed: _busy
                    ? null
                    : () {
                        final refreshed = _load();
                        setState(() {
                          _snapshot = refreshed;
                        });
                      },
                child: Text(l10n.versionOperationFailed),
              ),
            );
          }
          if (!value.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = value.data!;
          final head = data.head;
          final cleanup = data.versions
              .where(
                (v) =>
                    v.id != head?.versionId &&
                    v.location != null &&
                    !v.retained,
              )
              .toList();
          final ordered = data.versions.reversed.toList();
          return Align(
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
                  Text(l10n.versionStoragePolicy),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton.icon(
                        key: const Key('publication-add-version'),
                        onPressed: _busy ? null : _add,
                        icon: const Icon(Icons.upload_file_outlined),
                        label: Text(l10n.versionAdd),
                      ),
                      if (cleanup.isNotEmpty && head != null)
                        OutlinedButton.icon(
                          key: const Key('publication-finish-update'),
                          onPressed: _busy
                              ? null
                              : () => _clear(cleanup, head.generation),
                          icon: const Icon(Icons.cleaning_services_outlined),
                          label: Text(l10n.versionFinishUpdate),
                        ),
                    ],
                  ),
                  if (ordered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(l10n.versionHistoryEmpty),
                    ),
                  for (final (index, version) in ordered.indexed)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 12,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  l10n.versionNumber(index + 1),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                if (version.id == head?.versionId)
                                  Chip(label: Text(l10n.versionCurrent)),
                                if (version.location == null)
                                  Chip(
                                    label: Text(l10n.versionOriginalMissing),
                                  ),
                              ],
                            ),
                            Text(
                              version.fileName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${MaterialLocalizations.of(context).formatMediumDate(version.createdAt.toLocal())} · ${_size(version.byteLength)}',
                            ),
                            if (version.id != head?.versionId &&
                                version.location != null &&
                                head != null) ...[
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(l10n.versionKeepOriginal),
                                value: version.retained,
                                onChanged: _busy
                                    ? null
                                    : (value) => _run(
                                        () => ref
                                            .read(
                                              publicationVersionRepositoryProvider,
                                            )
                                            .retain(
                                              widget.publication.id,
                                              version.id,
                                              value!,
                                            ),
                                      ),
                              ),
                              Wrap(
                                spacing: 12,
                                runSpacing: 8,
                                children: [
                                  TextButton(
                                    key: ValueKey(
                                      'publication-migrate-${version.id}',
                                    ),
                                    onPressed: _busy
                                        ? null
                                        : () => Navigator.push<void>(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  AnnotationDifferencesPage(
                                                    publication:
                                                        widget.publication,
                                                    sourceVersion: version,
                                                  ),
                                            ),
                                          ),
                                    child: Text(l10n.annDifferencesTitle),
                                  ),
                                  TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () =>
                                              _select(version, head.generation),
                                    child: Text(l10n.versionUseOriginal),
                                  ),
                                  TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _clear([
                                            version,
                                          ], head.generation),
                                    child: Text(l10n.versionClearOriginals),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

String _size(int bytes) => bytes < 1024 * 1024
    ? '${(bytes / 1024).toStringAsFixed(1)} KiB'
    : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';
