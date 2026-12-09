import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/audio/audio_organization_repository.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AudioOrganizationPage extends ConsumerStatefulWidget {
  const AudioOrganizationPage({
    super.key,
    required this.publicationId,
    required this.title,
  });
  final String publicationId;
  final String title;
  @override
  ConsumerState<AudioOrganizationPage> createState() =>
      _AudioOrganizationPageState();
}

class _AudioOrganizationPageState extends ConsumerState<AudioOrganizationPage> {
  final _selected = <String>{};
  bool _busy = false;
  String? _error;

  Future<void> _run(
    Future<void> Function() operation, {
    String? targetId,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final controller = ref.read(audioControllerProvider);
      final playingBook = controller.state.track?.publicationId;
      if (playingBook != null &&
          (playingBook == widget.publicationId || playingBook == targetId)) {
        await controller.stop();
        // 播放器把保存失败反映为状态；未成功结束前不能改变音轨归属。
        if (controller.state.track != null) {
          throw StateError('Unable to save playback before organization');
        }
      }
      await operation();
      ref.invalidate(readingProgressProvider(widget.publicationId));
      if (targetId != null) ref.invalidate(readingProgressProvider(targetId));
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AudioOrganizationConflict
              ? AppLocalizations.of(context).audioOrganizationConflict
              : AppLocalizations.of(context).audioOrganizationFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _move(List<AudioTrack> tracks) async {
    final l10n = AppLocalizations.of(context);
    final books =
        (await ref.read(publicationRepositoryProvider).listPublications())
            .where(
              (book) =>
                  book.id != widget.publicationId &&
                  book.format == PublicationFormat.audio &&
                  book.assets.any((a) => a.kind.isReadableLocalFile),
            )
            .toList();
    if (!mounted) return;
    final target = await showDialog<Publication>(
      context: context,
      builder: (context) => FbooksDialog(
        title: Text(l10n.audioChooseTargetBook),
        content: books.isEmpty
            ? Text(l10n.audioNoTargetBook)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final book in books)
                    ListTile(
                      title: Text(book.title),
                      subtitle: Text(
                        [...book.authors, book.source.name].join(' · '),
                      ),
                      onTap: () => Navigator.pop(context, book),
                    ),
                ],
              ),
      ),
    );
    if (target == null || !mounted) return;
    final ids = tracks
        .where((track) => _selected.contains(track.id))
        .map((t) => t.id)
        .toList();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => FbooksDialog(
        title: Text(l10n.audioMoveTracks),
        content: Text(
          l10n.audioMoveTracksConfirmation(ids.length, target.title),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.audioMoveTracks),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _run(() async {
      await ref.read(audioPublicationTracksProvider).prepare(target.id);
      await ref
          .read(audioOrganizationRepositoryProvider)
          .move(
            sourceId: widget.publicationId,
            targetId: target.id,
            trackIds: ids,
          );
      if (mounted) {
        setState(_selected.clear);
        if (ids.length == tracks.length) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    }, targetId: target.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tracks = ref.watch(audioTracksProvider(widget.publicationId));
    final audioBook =
        ref
            .watch(libraryPublicationsProvider)
            .asData
            ?.value
            .any(
              (b) =>
                  b.id == widget.publicationId &&
                  b.format == PublicationFormat.audio,
            ) ??
        false;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.audioOrganizeTracks)),
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(),
          Padding(padding: const EdgeInsets.all(16), child: Text(widget.title)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(l10n.audioOrganizationHint),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: tracks.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) =>
                  Center(child: Text(l10n.audioOrganizationFailed)),
              data: (items) => Column(
                children: [
                  if (audioBook)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Wrap(
                        spacing: 12,
                        children: [
                          TextButton(
                            onPressed: _busy || items.isEmpty
                                ? null
                                : () => setState(() {
                                    if (_selected.length == items.length) {
                                      _selected.clear();
                                    } else {
                                      _selected.addAll(items.map((t) => t.id));
                                    }
                                  }),
                            child: Text(l10n.selectAll),
                          ),
                          FilledButton.tonal(
                            onPressed: _busy || _selected.isEmpty
                                ? null
                                : () async {
                                    try {
                                      await _move(items);
                                    } catch (_) {
                                      if (mounted) {
                                        setState(
                                          () => _error =
                                              l10n.audioOrganizationFailed,
                                        );
                                      }
                                    }
                                  },
                            child: Text(l10n.audioMoveTracks),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final track = items[index];
                        Future<void> reorder(int offset) => _run(() async {
                          final ids = items.map((t) => t.id).toList();
                          final id = ids.removeAt(index);
                          ids.insert(index + offset, id);
                          await ref
                              .read(audioOrganizationRepositoryProvider)
                              .reorder(widget.publicationId, ids);
                        });
                        return ListTile(
                          key: ValueKey(track.id),
                          leading: audioBook
                              ? Checkbox(
                                  value: _selected.contains(track.id),
                                  onChanged: _busy
                                      ? null
                                      : (selected) => setState(() {
                                          selected == true
                                              ? _selected.add(track.id)
                                              : _selected.remove(track.id);
                                        }),
                                )
                              : Text('${index + 1}'),
                          title: Text(
                            '${index + 1}. ${track.title}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: l10n.audioMoveUp,
                                icon: const Icon(Icons.arrow_upward),
                                onPressed: _busy || index == 0
                                    ? null
                                    : () => reorder(-1),
                              ),
                              IconButton(
                                tooltip: l10n.audioMoveDown,
                                icon: const Icon(Icons.arrow_downward),
                                onPressed: _busy || index == items.length - 1
                                    ? null
                                    : () => reorder(1),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
