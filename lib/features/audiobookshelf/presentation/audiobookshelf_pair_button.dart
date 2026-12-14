import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_ebook.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_progress_sync.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/library/presentation/library_navigation.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AudiobookshelfPairButton extends ConsumerStatefulWidget {
  const AudiobookshelfPairButton({super.key, required this.publication});
  final Publication publication;
  @override
  ConsumerState<AudiobookshelfPairButton> createState() => _PairState();
}

class _PairState extends ConsumerState<AudiobookshelfPairButton> {
  bool _busy = false;
  String? _missing;

  Future<void> _open(Publication? local) async {
    setState(() => _busy = true);
    final l = AppLocalizations.of(context);
    try {
      if (local != null && _missing != local.id) {
        final id = local.id;
        if (!await ref
            .read(managedFileImportProvider)
            .availableLocally(local)) {
          if (mounted) setState(() => _missing = id);
          return;
        }
      } else {
        local = await ref
            .read(trackedDownloadsProvider)
            .ebook(widget.publication);
        _missing = null;
      }
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        openLibraryPublication(context, ref, local);
      }
    } catch (e) {
      if (!mounted) return;
      final message = switch (e) {
        EbookFailure.absent => l.absEbookAbsent,
        EbookFailure.unsupported ||
        RemoteFileFailure.invalidFile => l.absEbookUnsupported,
        MansouImportCancelled() => l.downloadCancelled,
        MansouRequestException(statusCode: 401 || 403) => l.absEbookDenied,
        RemoteFileFailure.space => l.smbSpace,
        RemoteFileFailure.changed || AudioSyncFailure.changed => l.smbChanged,
        _ => l.absEbookFailed,
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final origin = ebookOrigin(widget.publication);
    final links = ebookLinks(widget.publication);
    if (origin == null && links.isEmpty) return const SizedBox.shrink();
    final books = ref.watch(libraryPublicationsProvider).value;
    if (books == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    if (origin != null) {
      final local = books
          .where((b) => ebookLinks(b).contains(origin))
          .firstOrNull;
      return OutlinedButton.icon(
        onPressed: _busy ? null : () => _open(local),
        icon: _busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                local == null || _missing != null
                    ? Icons.download
                    : Icons.menu_book,
              ),
        label: Text(
          local == null
              ? l.absEbookDownload
              : _missing == local.id
              ? l.absEbookRepair
              : l.absEbookOpen,
        ),
      );
    }
    final matches = books.where((b) => links.contains(ebookOrigin(b))).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final audio in matches)
          OutlinedButton.icon(
            icon: const Icon(Icons.headphones),
            label: Text(
              matches.length == 1
                  ? l.absEbookAudio
                  : '${l.absEbookAudio} · ${audio.title} · ${audio.source.name}',
            ),
            onPressed: () => openLibraryPublication(context, ref, audio),
          ),
      ],
    );
  }
}
