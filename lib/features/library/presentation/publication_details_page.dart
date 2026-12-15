import 'package:fbooks/features/webdav/presentation/epub_sync_page.dart';
import 'package:fbooks/features/audiobookshelf/presentation/audiobookshelf_pair_button.dart';
import 'package:fbooks/features/audiobookshelf/presentation/audiobookshelf_sync_page.dart';
import 'package:fbooks/features/kavita/presentation/kavita_progress_sync_page.dart';
import 'package:fbooks/features/library/presentation/publication_file_menu.dart';
import 'package:fbooks/features/library/presentation/publication_metadata_editor.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart';
import 'package:fbooks/features/reader/presentation/reader_workspace_page.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/library/library_publication_remover.dart';
import 'package:fbooks/application/reader/publication_content_info.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/features/library/presentation/publication_versions_page.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

final _logger = Logger('ui.publication_details');

/// Displays the metadata and saved reading state for a library publication.
class PublicationDetailsPage extends ConsumerStatefulWidget {
  const PublicationDetailsPage({super.key, required this.publication});

  final Publication publication;

  @override
  ConsumerState<PublicationDetailsPage> createState() =>
      _PublicationDetailsPageState();
}

class _PublicationDetailsPageState
    extends ConsumerState<PublicationDetailsPage> {
  late Publication publication = widget.publication;

  Future<void> _edit() async {
    try {
      final latest = await ref
          .read(publicationRepositoryProvider)
          .findById(publication.id);
      if (!mounted) return;
      if (latest == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).metadataMissing)),
        );
        return;
      }
      final updated = await showDialog<Publication>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PublicationMetadataEditor(publication: latest),
      );
      if (updated != null && mounted) setState(() => publication = updated);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).metadataSaveFailed),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(readingProgressProvider(publication.id));
    final contentInfo = ref.watch(
      publicationContentInfoProvider(publication.id),
    );
    return Scaffold(
      appBar: fbooksAppBar(
        title: Text(AppLocalizations.of(context).publicationDetails),
        actions: [
          if (supportsPublicationVersions(publication.format))
            IconButton(
              key: const Key('publication-version-history'),
              tooltip: AppLocalizations.of(context).publicationVersions,
              icon: const Icon(Icons.history),
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) =>
                        PublicationVersionsPage(publication: publication),
                  ),
                );
                final latest = await ref
                    .read(publicationRepositoryProvider)
                    .findById(publication.id);
                if (mounted && latest != null) {
                  setState(() => publication = latest);
                }
              },
            ),
          PublicationFileMenu(publication: publication),
          IconButton(
            key: const Key('publication-edit-metadata'),
            tooltip: AppLocalizations.of(context).metadataEdit,
            onPressed: _edit,
            icon: const Icon(Icons.edit_outlined),
          ),
          if (catalogBookFromPublication(publication) case final book?)
            IconButton(
              tooltip: AppLocalizations.of(context).downloadToDevice,
              icon: const Icon(Icons.cloud_download_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => CatalogBookDetailsPage(book: book),
                ),
              ),
            ),
          if (publication.source.kind == LibrarySourceKind.local)
            IconButton(
              tooltip: AppLocalizations.of(context).repairLocalFile,
              onPressed: () =>
                  repairLocalPublication(context, ref, publication),
              icon: const Icon(Icons.build_outlined),
            ),
          IconButton(
            tooltip: AppLocalizations.of(context).removeFromLibrary,
            onPressed: () =>
                confirmPublicationRemoval(context, ref, publication),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => _PublicationDetailsContent(
          publication: publication,
          progress: progress,
          contentInfo: contentInfo,
          desktop: constraints.maxWidth >= 960,
        ),
      ),
    );
  }
}

class _PublicationDetailsContent extends StatelessWidget {
  const _PublicationDetailsContent({
    required this.publication,
    required this.progress,
    required this.contentInfo,
    required this.desktop,
  });

  final Publication publication;
  final AsyncValue<ReadingProgress?> progress;
  final AsyncValue<PublicationContentInfo?> contentInfo;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final title = Text(
      publication.title,
      style: Theme.of(context).textTheme.headlineMedium
          ?.copyWith(fontWeight: FontWeight.w800),
    );
    final author = Text(
      publication.authors.isEmpty
          ? AppLocalizations.of(context).unknownAuthor
          : publication.authors.join(', '),
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
    final book = catalogBookFromPublication(publication);
    final needsDownload =
        book != null &&
        !book.canReadOnline &&
        !publication.assets.any((asset) => asset.kind.isReadableLocalFile);
    final readingAction = FilledButton.icon(
      onPressed: _isReadable(publication)
          ? () => needsDownload
                ? Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => CatalogBookDetailsPage(book: book),
                    ),
                  )
                : _openReader(context, publication)
          : null,
      icon: Icon(
        publication.format == PublicationFormat.audio
            ? Icons.headphones_outlined
            : Icons.menu_book_outlined,
      ),
      label: Text(
        needsDownload
            ? AppLocalizations.of(context).downloadToDevice
            : publication.format == PublicationFormat.audio
            ? AppLocalizations.of(context).audioOpenPlayer
            : progress.asData?.value == null
            ? AppLocalizations.of(context).startReading
            : AppLocalizations.of(context).continueReading,
      ),
    );
    final details = _DetailsCard(
      children: [
        _DetailRow(
          label: AppLocalizations.of(context).metadataRating,
          value: publication.rating == null
              ? AppLocalizations.of(context).metadataUnrated
              : '${publication.rating} / 5',
        ),
        for (final field in [
          PublicationMetadataField.publisher,
          PublicationMetadataField.language,
          PublicationMetadataField.identifier,
          PublicationMetadataField.series,
          PublicationMetadataField.seriesNumber,
        ])
          if (publication.metadataValue(field) case final String value
              when value.isNotEmpty)
            _DetailRow(
              label: metadataFieldLabel(AppLocalizations.of(context), field),
              value: value,
            ),
        _DetailRow(
          label: AppLocalizations.of(context).published,
          value: publication.publishedAt == null
              ? AppLocalizations.of(context).notAvailable
              : publicationDateText(publication.publishedAt!),
        ),
        _DetailRow(
          label: AppLocalizations.of(context).publicationFileLocation,
          value: publicationFileOwnershipLabel(
            publication,
            AppLocalizations.of(context),
          ),
        ),
        _DetailRow(
          label: AppLocalizations.of(context).formatLabel,
          value: _formatLabel(context, publication.format),
        ),
        _DetailRow(
          label: _contentLengthLabel(context, contentInfo),
          value: contentInfo.when(
            data: (value) => _contentLengthValue(context, value),
            loading: () => AppLocalizations.of(context).loading,
            error: (_, _) => AppLocalizations.of(context).unavailable,
          ),
        ),
        _DetailRow(
          label: AppLocalizations.of(context).sourceLabel,
          value: _sourceLabel(context, publication),
        ),
        _DetailRow(
          label: AppLocalizations.of(context).readingProgressLabel,
          value: progress.when(
            data: (value) => _readingPositionLabel(
              context,
              value,
              contentInfo.asData?.value,
            ),
            loading: () => AppLocalizations.of(context).loading,
            error: (_, _) => AppLocalizations.of(context).unavailable,
          ),
        ),
        _DetailRow(
          label: AppLocalizations.of(context).lastOpened,
          value: _lastOpenedLabel(context, publication.lastReadAt),
        ),
        _DetailRow(
          label: AppLocalizations.of(context).addedToLibrary,
          value: _dateLabel(context, publication.addedAt),
        ),
        _DetailRow(
          label: AppLocalizations.of(context).tags,
          value: publication.tags.isEmpty
              ? AppLocalizations.of(context).noTags
              : publication.tags.join(', '),
        ),
      ],
    );
    final description = publication.description;

    if (!desktop) {
      return SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
          children: [
            Center(
              child: PublicationCover(
                publication: publication,
                width: 184,
                height: 260,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            const SizedBox(height: 28),
            title,
            const SizedBox(height: 8),
            author,
            const SizedBox(height: 24),
            readingAction,
            EpubSyncButton(publication: publication),
            KavitaSyncButton(publication: publication),
            AudiobookshelfSyncButton(publication: publication),
            AudiobookshelfPairButton(publication: publication),
            const SizedBox(height: 28),
            Text(
              AppLocalizations.of(context).aboutBook,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            details,
            if (description != null) ...[
              const SizedBox(height: 28),
              Text(
                AppLocalizations.of(context).descriptionLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              _DetailsCard(children: [Text(description)]),
            ],
          ],
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          key: const Key('publication-details-desktop-content'),
          constraints: const BoxConstraints(maxWidth: 1080),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(48, 40, 48, 56),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PublicationCover(
                    publication: publication,
                    width: 230,
                    height: 326,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  const SizedBox(width: 40),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          title,
                          const SizedBox(height: 8),
                          author,
                          const SizedBox(height: 28),
                          SizedBox(width: 220, child: readingAction),
                          EpubSyncButton(publication: publication),
                          KavitaSyncButton(publication: publication),
                          AudiobookshelfSyncButton(publication: publication),
                          AudiobookshelfPairButton(publication: publication),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 40),
              Text(
                AppLocalizations.of(context).aboutBook,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              details,
              if (description != null) ...[
                const SizedBox(height: 28),
                Text(
                  AppLocalizations.of(context).descriptionLabel,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                _DetailsCard(children: [Text(description)]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> repairLocalPublication(
  BuildContext context,
  WidgetRef ref,
  Publication publication, {
  bool closePageOnSuccess = true,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    var imageFolder = false;
    if (publication.format == PublicationFormat.comicArchive &&
        publication.assets.any(
          (asset) =>
              asset.kind == PublicationAssetKind.importedSource &&
              asset.location.scheme == 'fbooks-image-folder',
        )) {
      final l10n = AppLocalizations.of(context);
      // 图片目录没有原始 CBZ；允许重选目录，同时保留文件替换能力。
      final choice = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => FbooksDialog(
          title: Text(l10n.repairLocalFile),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(l10n.importImageFolder),
                onTap: () => Navigator.of(dialogContext).pop(true),
              ),
              ListTile(
                leading: const Icon(Icons.insert_drive_file_outlined),
                title: Text(l10n.importLocalFiles),
                onTap: () => Navigator.of(dialogContext).pop(false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.cancel),
            ),
          ],
        ),
      );
      if (choice == null || !context.mounted) return;
      imageFolder = choice;
    }
    final replacement = imageFolder
        ? await ref.read(localImageFolderPickerProvider).pick()
        : publication.format == PublicationFormat.markdown ||
              publication.format == PublicationFormat.html
        ? await ref
              .read(localDocumentFolderPickerProvider)
              .pick(format: publication.format)
        : await ref
              .read(localPublicationPickerProvider)
              .pickReplacement(publication.format);
    if (replacement == null) return;
    if (!context.mounted) {
      await replacement.access?.release();
      return;
    }
    await ref
        .read(localPublicationRepairerProvider)
        .repair(publicationId: publication.id, replacement: replacement);
    if (!context.mounted) {
      return;
    }
    ref.invalidate(comicReaderSessionProvider(publication.id));
    ref.invalidate(flowReadingSessionProvider(publication.id));
    if (closePageOnSuccess) {
      Navigator.of(context).pop();
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).fileRepaired(publication.title),
        ),
      ),
    );
  } catch (error, stackTrace) {
    _logger.severe(
      'Local file repair action failed: errorType=${error.runtimeType}.',
      null,
      stackTrace,
    );
    if (!context.mounted) {
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).unableToRepairFile(error.toString()),
        ),
      ),
    );
  }
}

Future<void> confirmPublicationRemoval(
  BuildContext context,
  WidgetRef ref,
  Publication publication, {
  bool closePageOnSuccess = true,
}) async {
  final downloadFiles = managedDownloadFiles(publication);
  final deleteDownload = await showDialog<bool>(
    context: context,
    builder: (context) => FbooksDialog(
      destructive: true,
      title: Text(AppLocalizations.of(context).removePublicationTitle),
      content: Text(
        downloadFiles.isEmpty
            ? AppLocalizations.of(context)
                  .removeLocalDescription(publication.title)
            : AppLocalizations.of(context)
                  .removeDownloadDescription(publication.title),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppLocalizations.of(context).cancel),
        ),
        if (downloadFiles.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).removeKeepDownload),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(downloadFiles.isNotEmpty),
          child: Text(
            downloadFiles.isEmpty
                ? AppLocalizations.of(context).removeFromLibrary
                : AppLocalizations.of(context).removeDeleteDownload,
          ),
        ),
      ],
    ),
  );
  if (!context.mounted || deleteDownload == null) {
    return;
  }

  final messenger = ScaffoldMessenger.of(context);
  try {
    final result = await ref
        .read(libraryPublicationRemoverProvider)
        .remove(publication.id, deleteManagedFiles: deleteDownload);
    if (!context.mounted) {
      return;
    }
    if (closePageOnSuccess) {
      Navigator.of(context).pop();
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.filesNotDeleted.isEmpty
              ? AppLocalizations.of(context)
                    .publicationRemoved(publication.title)
              : AppLocalizations.of(context)
                    .publicationRemovedFileRetained(publication.title),
        ),
      ),
    );
  } catch (error, stackTrace) {
    _logger.severe(
      'Publication removal action failed: errorType=${error.runtimeType}.',
      null,
      stackTrace,
    );
    if (!context.mounted) {
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context)
              .unableToRemovePublication(error.toString()),
        ),
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(children: children),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 20),
        Flexible(child: Text(value, textAlign: TextAlign.end)),
      ],
    ),
  );
}

bool _isReadable(Publication publication) => switch (publication.format) {
  PublicationFormat.audio ||
  PublicationFormat.comicArchive ||
  PublicationFormat.epub ||
  PublicationFormat.mobi ||
  PublicationFormat.fb2 ||
  PublicationFormat.markdown ||
  PublicationFormat.html ||
  PublicationFormat.pdf ||
  PublicationFormat.text => true,
  PublicationFormat.comicDirectory => false,
};

void _openReader(BuildContext context, Publication publication) {
  openReaderWorkspace(context, publication);
}

String _formatLabel(BuildContext context, PublicationFormat format) =>
    switch (format) {
      PublicationFormat.comicArchive => AppLocalizations.of(context).cbzComic,
      PublicationFormat.comicDirectory => AppLocalizations.of(
        context,
      ).comicDirectory,
      PublicationFormat.audio => AppLocalizations.of(context).audioTitle,
      PublicationFormat.epub => AppLocalizations.of(context).epubEbook,
      PublicationFormat.mobi => 'MOBI/KF8',
      PublicationFormat.fb2 => 'FB2',
      PublicationFormat.markdown => 'Markdown',
      PublicationFormat.html => 'HTML',
      PublicationFormat.pdf => AppLocalizations.of(context).pdfDocument,
      PublicationFormat.text => AppLocalizations.of(context).plainText,
    };

String _sourceLabel(BuildContext context, Publication publication) {
  if (publication.source.kind == LibrarySourceKind.local) {
    return AppLocalizations.of(context).localLibrary;
  }
  final endpoint = publication.source.endpoint;
  return endpoint == null
      ? publication.source.name
      : '${publication.source.name} · ${endpoint.host}';
}

String _contentLengthLabel(
  BuildContext context,
  AsyncValue<PublicationContentInfo?> contentInfo,
) => switch (contentInfo.asData?.value?.unit) {
  PublicationContentUnit.page => AppLocalizations.of(context).totalPages,
  PublicationContentUnit.chapter => AppLocalizations.of(context).chaptersLabel,
  null => AppLocalizations.of(context).lengthLabel,
};

String _contentLengthValue(
  BuildContext context,
  PublicationContentInfo? info,
) => switch (info) {
  PublicationContentInfo(:final total, unit: PublicationContentUnit.page) =>
    AppLocalizations.of(context).pagesCount(total),
  PublicationContentInfo(:final total, unit: PublicationContentUnit.chapter) =>
    AppLocalizations.of(context).chaptersCount(total),
  null => AppLocalizations.of(context).unavailable,
};

String _readingPositionLabel(
  BuildContext context,
  ReadingProgress? progress,
  PublicationContentInfo? contentInfo,
) {
  final l10n = AppLocalizations.of(context);
  final total = contentInfo?.total;
  return switch (progress?.locator) {
    ComicPageLocator(:final pageIndex, :final chapterId) =>
      total == null || chapterId != null
          ? l10n.pageNumber(pageIndex + 1)
          : l10n.pageOfTotal(pageIndex + 1, total),
    PdfPageLocator(:final pageNumber) =>
      total == null
          ? l10n.pageNumber(pageNumber)
          : l10n.pageOfTotal(pageNumber, total),
    TextOffsetLocator(:final chapterIndex) =>
      total == null
          ? l10n.chapterNumber(chapterIndex + 1)
          : l10n.chapterOfTotal(chapterIndex + 1, total),
    AudioLocator(:final position) => audioTime(position),
    EpubCfiLocator() || TextMultiChapterLocator() => l10n.savedReadingPosition,
    null => l10n.notOpenedYet,
  };
}

String _dateLabel(BuildContext context, DateTime? date) => date == null
    ? AppLocalizations.of(context).notAvailable
    : MaterialLocalizations.of(context).formatMediumDate(date.toLocal());

String _lastOpenedLabel(BuildContext context, DateTime? date) {
  if (date == null) {
    return AppLocalizations.of(context).neverOpened;
  }
  final localizations = MaterialLocalizations.of(context);
  final local = date.toLocal();
  return '${localizations.formatMediumDate(local)} ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}
