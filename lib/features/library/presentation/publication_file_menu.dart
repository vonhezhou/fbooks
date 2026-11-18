import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/publication_file_actions.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

final _logger = Logger('ui.publication_files');

enum _Action { shareBook, shareMetadata, saveBook, saveMetadata, reveal }

bool hasPublicationLocalFile(Publication publication) => publication.assets.any(
  (asset) =>
      asset.kind.isReadableLocalFile ||
      publication.format == PublicationFormat.audio &&
          asset.kind == PublicationAssetKind.managedAudio,
);

String publicationFileOwnershipLabel(
  Publication publication,
  AppLocalizations l10n,
) {
  final file = publication.assets
      .where(
        (asset) =>
            asset.kind.isReadableLocalFile ||
            publication.format == PublicationFormat.audio &&
                asset.kind == PublicationAssetKind.managedAudio,
      )
      .firstOrNull;
  if (file == null) return l10n.publicationNoLocalFile;
  return file.kind.isManagedByFbooks ||
          publication.source.kind != LibrarySourceKind.local
      ? l10n.publicationManagedFile
      : l10n.publicationOriginalFile;
}

class PublicationFileMenu extends ConsumerStatefulWidget {
  const PublicationFileMenu({super.key, required this.publication});
  final Publication publication;
  @override
  ConsumerState<PublicationFileMenu> createState() =>
      _PublicationFileMenuState();
}

class _PublicationFileMenuState extends ConsumerState<PublicationFileMenu> {
  var _busy = false;
  Future<void> _act(_Action action) async {
    final platform = ref.read(publicationFilePlatformProvider);
    final actions = ref.read(publicationFileActionsProvider);
    final render = context.findRenderObject() as RenderBox;
    final origin = render.localToGlobal(Offset.zero) & render.size;
    PreparedPublicationExport? file;
    var retain = false;
    setState(() => _busy = true);
    try {
      if (action == _Action.reveal) {
        await platform.reveal(
          await actions.resolveForReveal(widget.publication.id),
        );
        return;
      }
      file = await actions.prepare(
        widget.publication.id,
        action == _Action.shareMetadata || action == _Action.saveMetadata
            ? PublicationExportKind.metadata
            : PublicationExportKind.book,
      );
      if (!mounted) return;
      if (action == _Action.shareBook || action == _Action.shareMetadata) {
        // 通道异常也可能发生在交接后，保留缓存，避免接收方读到已删除文件。
        retain = true;
        final outcome = await platform.share(
          file,
          x: origin.left,
          y: origin.top,
          width: origin.width,
          height: origin.height,
        );
        retain = outcome != PublicationShareOutcome.cancelled;
      } else {
        final saved = await platform.saveCopy(file);
        if (saved && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context).publicationCopySaved),
            ),
          );
        }
      }
    } catch (error, stack) {
      _logger.warning(
        'Publication file action failed: ${error.runtimeType}.',
        null,
        stack,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).publicationFileFailed),
          ),
        );
      }
    } finally {
      await file?.release(retain: retain);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final platform = ref.watch(publicationFilePlatformProvider);
    final l10n = AppLocalizations.of(context);
    final local = hasPublicationLocalFile(widget.publication);
    return PopupMenuButton<_Action>(
      key: const Key('publication-file-menu'),
      enabled: !_busy,
      tooltip: _busy ? l10n.publicationFileBusy : l10n.publicationFileMenu,
      icon: _busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.more_vert),
      onSelected: _act,
      itemBuilder: (_) => [
        if (platform.canShareFiles) ...[
          PopupMenuItem(
            value: _Action.shareBook,
            enabled: local,
            child: Text(l10n.publicationShareFile),
          ),
          PopupMenuItem(
            value: _Action.shareMetadata,
            child: Text(l10n.publicationShareMetadata),
          ),
        ],
        if (platform.canSaveCopy) ...[
          PopupMenuItem(
            value: _Action.saveBook,
            enabled: local,
            child: Text(l10n.publicationSaveFile),
          ),
          PopupMenuItem(
            value: _Action.saveMetadata,
            child: Text(l10n.publicationSaveMetadata),
          ),
        ],
        if (platform.canReveal)
          PopupMenuItem(
            value: _Action.reveal,
            enabled: local,
            child: Text(l10n.publicationReveal),
          ),
      ],
    );
  }
}
