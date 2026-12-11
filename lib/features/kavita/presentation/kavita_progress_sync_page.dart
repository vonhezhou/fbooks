import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/kavita/kavita_progress_sync.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class KavitaSyncButton extends ConsumerWidget {
  const KavitaSyncButton({super.key, required this.publication});
  final Publication publication;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (publication.source.kind != LibrarySourceKind.kavita) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
      key: const Key('kavita-sync-open'),
      icon: const Icon(Icons.sync),
      label: Text(AppLocalizations.of(context).kavitaSyncTitle),
      onPressed: () async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) =>
                KavitaProgressSyncPage(publicationId: publication.id),
          ),
        );
        ref.invalidate(readingProgressProvider(publication.id));
      },
    );
  }
}

class KavitaProgressSyncPage extends ConsumerStatefulWidget {
  const KavitaProgressSyncPage({super.key, required this.publicationId});
  final String publicationId;
  @override
  ConsumerState<KavitaProgressSyncPage> createState() => _SyncState();
}

class _SyncState extends ConsumerState<KavitaProgressSyncPage> {
  final _cancel = MansouImportCancellation();
  KavitaSyncPreview? _preview;
  KavitaSyncLocal? _local;
  Object? _error;
  bool _busy = false, _success = false;

  @override
  void dispose() {
    _cancel.isCancelled = true;
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
      _preview = null;
      _success = false;
    });
    try {
      final sync = ref.read(kavitaProgressSyncProvider);
      _local = await sync.store.load(widget.publicationId);
      final preview = await sync.preview(widget.publicationId, _cancel);
      if (mounted) {
        setState(() {
          _preview = preview;
          _local = preview.local;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _position(int? page, KavitaProgressTarget target) {
    final l = AppLocalizations.of(context);
    if (page == null) return l.kavitaSyncNoLocal;
    if (page == target.pages) return l.kavitaSyncComplete;
    if (page == 0) {
      return target.pdf
          ? l.kavitaSyncUnread
          : l.kavitaSyncPage(1, target.pages);
    }
    return l.kavitaSyncPage(target.pdf ? page : page + 1, target.pages);
  }

  Future<void> _confirm(KavitaSyncDirection direction) async {
    final preview = _preview;
    if (preview == null || _busy) return;
    final l = AppLocalizations.of(context);
    final upload = direction == KavitaSyncDirection.upload;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => FbooksDialog(
        title: Text(upload ? l.kavitaSyncUpload : l.kavitaSyncAdopt),
        content: Text(
          '${l.kavitaSyncLocal}: ${_position(preview.localPage, preview.target)}\n'
          '${l.kavitaSyncRemote}: ${_position(preview.remote.page, preview.target)}\n\n'
          '${upload ? l.kavitaSyncUploadConfirm : l.kavitaSyncAdoptConfirm}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(upload ? l.kavitaSyncUpload : l.kavitaSyncAdopt),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _success = false;
    });
    try {
      await ref
          .read(kavitaProgressSyncProvider)
          .confirm(preview, direction, _cancel);
      if (mounted) {
        ref.invalidate(readingProgressProvider(widget.publicationId));
        setState(() {
          _success = true;
          _preview = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _preview = null;
        });
      }
    } finally {
      if (mounted) {
        try {
          _local = await ref
              .read(kavitaProgressSyncProvider)
              .store
              .load(widget.publicationId);
        } catch (_) {
          /* 原书或来源已删除时保持当前安全错误提示。 */
        }
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final preview = _preview;
    final error = switch (_error) {
      KavitaSyncUnsupported() => l.kavitaSyncUnsupported,
      KavitaSyncChanged() || KavitaOriginalChanged() => l.kavitaSyncChanged,
      null => null,
      _ => l.kavitaSyncFailure,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l.kavitaSyncTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (_local != null)
                  Text(
                    _local!.publication.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                const SizedBox(height: 16),
                Text(l.kavitaSyncHelp),
                const SizedBox(height: 12),
                Text(l.kavitaSyncRace),
                const SizedBox(height: 24),
                if (_busy) const LinearProgressIndicator(),
                if (error != null)
                  Text(error, key: const Key('kavita-sync-error')),
                if (_success)
                  Text(
                    l.kavitaSyncSuccess,
                    key: const Key('kavita-sync-success'),
                  ),
                if (_local?.record?.operation != null && preview == null)
                  Text(l.kavitaSyncPending),
                if (preview != null) ...[
                  Text(switch (preview.status) {
                    KavitaSyncStatus.firstSync => l.kavitaSyncFirst,
                    KavitaSyncStatus.same => l.kavitaSyncSame,
                    KavitaSyncStatus.localChanged => l.kavitaSyncLocalChanged,
                    KavitaSyncStatus.remoteChanged => l.kavitaSyncRemoteChanged,
                    KavitaSyncStatus.conflict => l.kavitaSyncConflict,
                    KavitaSyncStatus.pending => l.kavitaSyncPending,
                  }),
                  ListTile(
                    title: Text(l.kavitaSyncLocal),
                    subtitle: Text(
                      _position(preview.localPage, preview.target),
                    ),
                  ),
                  ListTile(
                    title: Text(l.kavitaSyncRemote),
                    subtitle: Text(
                      _position(preview.remote.page, preview.target),
                    ),
                  ),
                  if (_local?.record?.beforeRemote case final previous?) ...[
                    Text(l.kavitaSyncBefore),
                    Text(
                      '${l.kavitaSyncRemote}: ${_position(previous.page, preview.target)}',
                    ),
                    if (_local?.record?.beforeLocal?.locator
                        case final ComicPageLocator locator)
                      Text(
                        '${l.kavitaSyncLocal}: ${l.kavitaSyncPage(locator.pageIndex + 1, preview.target.pages)}',
                      ),
                    if (_local?.record?.beforeLocal?.locator
                        case final PdfPageLocator locator)
                      Text(
                        '${l.kavitaSyncLocal}: ${l.kavitaSyncPage(locator.pageNumber, preview.target.pages)}',
                      ),
                  ],
                  const SizedBox(height: 16),
                  if (preview.localPage != null && !preview.canUpload)
                    Text(l.kavitaSyncUnbound),
                  FilledButton(
                    onPressed: _busy || !preview.canUpload
                        ? null
                        : () => _confirm(KavitaSyncDirection.upload),
                    child: Text(l.kavitaSyncUpload),
                  ),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _confirm(KavitaSyncDirection.adopt),
                    child: Text(l.kavitaSyncAdopt),
                  ),
                ],
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _load,
                  icon: const Icon(Icons.refresh),
                  label: Text(l.kavitaSyncVerify),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
