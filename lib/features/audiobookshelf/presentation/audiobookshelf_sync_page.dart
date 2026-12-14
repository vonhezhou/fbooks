import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_progress_sync.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AudiobookshelfSyncButton extends ConsumerWidget {
  const AudiobookshelfSyncButton({super.key, required this.publication});
  final Publication publication;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (publication.source.kind != LibrarySourceKind.audiobookshelf ||
        publication.format != PublicationFormat.audio ||
        !publication.assets.any(
          (a) => a.kind == PublicationAssetKind.managedFile,
        )) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
      icon: const Icon(Icons.sync),
      label: Text(AppLocalizations.of(context).absSyncTitle),
      onPressed: () async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => AudiobookshelfSyncPage(publication: publication),
          ),
        );
        if (context.mounted) {
          ref.invalidate(readingProgressProvider(publication.id));
        }
      },
    );
  }
}

class AudiobookshelfSyncPage extends ConsumerStatefulWidget {
  const AudiobookshelfSyncPage({super.key, required this.publication});
  final Publication publication;
  @override
  ConsumerState<AudiobookshelfSyncPage> createState() => _SyncState();
}

class _SyncState extends ConsumerState<AudiobookshelfSyncPage> {
  final _cancel = MansouImportCancellation();
  AudioSyncPreview? _preview;
  Object? _error;
  bool _busy = false, _saved = false;
  @override
  void dispose() {
    _cancel.isCancelled = true;
    super.dispose();
  }

  String _positions(AppLocalizations l, AudioSyncPreview preview) {
    String clock(int ms) {
      final whole = audioTime(Duration(milliseconds: ms));
      return ms % 1000 == 0
          ? whole
          : '$whole.${(ms % 1000).toString().padLeft(3, "0")}';
    }

    String label(AudioSyncPosition? p) {
      if (p == null) return l.kavitaSyncNoLocal;
      if (p.timeMs == preview.totalMs) return l.absSyncFinished;
      final file = preview.tracks[p.index].title;
      return '${clock(p.timeMs)} · $file (+${clock(p.offsetMs)})';
    }

    return '${l.kavitaSyncLocal}\n${label(preview.local)}\n\n${l.kavitaSyncRemote}\n${label(preview.server)}';
  }

  Future<void> _run({bool? upload}) async {
    if (_busy) return;
    final preview = _preview;
    final id = widget.publication.id;
    if (upload != null) {
      if (preview == null) return;
      final l = AppLocalizations.of(context);
      final action = upload ? l.kavitaSyncUpload : l.kavitaSyncAdopt;
      final agreed = await showDialog<bool>(
        context: context,
        builder: (context) => FbooksDialog(
          title: Text(action),
          content: Text(
            '${_positions(l, preview)}\n\n${l.absSyncVerify}\n${upload ? l.kavitaSyncUploadConfirm : l.kavitaSyncAdoptConfirm}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      );
      if (!mounted || agreed != true) return;
    }
    setState(() {
      _busy = true;
      _saved = false;
      _error = null;
      _preview = null;
    });
    try {
      final sync = ref.read(audiobookshelfProgressSyncProvider);
      if (upload == null) {
        _preview = await sync.preview(id, _cancel);
      } else {
        await sync.confirm(preview!, upload: upload, cancel: _cancel);
        if (mounted) ref.invalidate(readingProgressProvider(id));
        _saved = true;
      }
    } catch (e) {
      _error = e;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final message = switch (_error) {
      AudioSyncFailure.changed => l.kavitaSyncChanged,
      AudioSyncFailure.playerOpen => l.absSyncPlaying,
      AudioSyncFailure.unsupported => l.absSyncUnsupported,
      AudioSyncFailure.unconfirmed => l.kavitaSyncPending,
      null => null,
      _ => l.kavitaSyncFailure,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l.absSyncTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  widget.publication.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Text(l.absSyncHelp),
                const SizedBox(height: 8),
                Text(l.kavitaSyncRace),
                const SizedBox(height: 20),
                if (_busy) const LinearProgressIndicator(),
                if (message != null) Text(message),
                if (_error == AudioSyncFailure.playerOpen)
                  TextButton(
                    onPressed: () async {
                      final controller = ref.read(audioControllerProvider);
                      if (controller.state.track?.publicationId ==
                          widget.publication.id) {
                        await controller.stop();
                      }
                      if (mounted) await _run();
                    },
                    child: Text(l.audioStop),
                  ),
                if (_saved) Text(l.kavitaSyncSuccess),
                if (_preview case final preview?) ...[
                  Text(_positions(l, preview)),
                  const SizedBox(height: 20),
                  Text(
                    preview.local == null && preview.server == null
                        ? l.absSyncEmpty
                        : preview.same
                        ? l.kavitaSyncSame
                        : l.absSyncChoose,
                  ),
                  if (preview.canAdopt)
                    OutlinedButton(
                      onPressed: () => _run(upload: false),
                      child: Text(l.kavitaSyncAdopt),
                    ),
                  if (preview.canUpload)
                    OutlinedButton(
                      onPressed: () => _run(upload: true),
                      child: Text(l.kavitaSyncUpload),
                    ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : () => _run(),
                  child: Text(l.kavitaSyncVerify),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
