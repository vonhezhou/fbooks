import 'package:fbooks/features/library/presentation/publication_group_entry.dart';
export 'package:fbooks/features/library/presentation/library_navigation.dart';
import 'package:fbooks/features/library/presentation/library_navigation.dart';
import 'package:fbooks/application/library/library_display_entries.dart';
import 'package:fbooks/features/audio/presentation/audio_series_page.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/features/collections/presentation/collection_membership_manager.dart';
import 'package:fbooks/features/library/presentation/publication_details_page.dart';
import 'package:fbooks/features/library/presentation/publication_card_grid_delegate.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fbooks/features/library/presentation/publication_browser_controls.dart';

const _libraryCoverAspectRatio = 3 / 4;
const _publicationCardFooterExtent = 72.0;

enum _PublicationAction {
  open,
  details,
  favorite,
  readLater,
  finished,
  collection,
  removeFromCollection,
  repair,
  delete,
}

class PublicationSliver extends ConsumerWidget {
  const PublicationSliver({
    super.key,
    required this.publications,
    required this.viewMode,
    required this.selectionMode,
    required this.selectedPublicationIds,
    required this.onSelectionChanged,
    required this.onSelectionStarted,
    this.collectionId,
    this.groupBooksBySeries = false,
    this.groupAudioBySeries = true,
  });

  final bool groupBooksBySeries;
  final bool groupAudioBySeries;
  final String? collectionId;
  final List<Publication> publications;
  final PublicationViewMode viewMode;
  final bool selectionMode;
  final Set<PublicationId> selectedPublicationIds;
  final ValueChanged<PublicationId> onSelectionChanged;
  final ValueChanged<PublicationId> onSelectionStarted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = libraryDisplayEntries(
      publications,
      groupBooksBySeries: groupBooksBySeries,
      groupAudioBySeries: groupAudioBySeries,
    );
    Widget groupWidget(LibraryDisplayEntry entry, {required bool card}) =>
        PublicationGroupEntry(
          entry: entry,
          card: card,
          selectionMode: selectionMode,
          selectedIds: selectedPublicationIds,
          onOpen: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => AudioSeriesPage(
                seriesKey: entry.series!.key,
                audioOnly: entry.isAudio,
                publicationIds: entry.books.map((book) => book.id).toSet(),
              ),
            ),
          ),
          onSelect: () {
            final allSelected = entry.books.every(
              (book) => selectedPublicationIds.contains(book.id),
            );
            for (final book in entry.books) {
              if (allSelected || !selectedPublicationIds.contains(book.id)) {
                onSelectionChanged(book.id);
              }
            }
          },
          onStartSelection: () {
            if (!selectionMode) {
              onSelectionStarted(entry.books.first.id);
              for (final book in entry.books.skip(1)) {
                onSelectionChanged(book.id);
              }
            } else {
              for (final book in entry.books) {
                if (!selectedPublicationIds.contains(book.id)) {
                  onSelectionChanged(book.id);
                }
              }
            }
          },
        );
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        if (viewMode == PublicationViewMode.cards) {
          final spacing = pageHorizontalPadding(context);
          return SliverPadding(
            padding: EdgeInsets.fromLTRB(spacing, 24, spacing, 96),
            sliver: SliverGrid(
              key: const Key('library-publication-grid'),
              gridDelegate: PublicationCardGridDelegate(
                crossAxisCount:
                    ((constraints.crossAxisExtent - spacing) / (150 + spacing))
                        .floor()
                        .clamp(2, 12),
                coverAspectRatio: _libraryCoverAspectRatio,
                footerExtent: _publicationCardFooterExtent,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
              ),
              delegate: SliverChildBuilderDelegate(childCount: entries.length, (
                context,
                index,
              ) {
                final entry = entries[index];
                if (entry.isGroup) return groupWidget(entry, card: true);
                final publication = entry.books.single;
                return _PublicationCard(
                  publication: publication,
                  collectionId: collectionId,
                  progress: ref
                      .watch(readingProgressProvider(publication.id))
                      .asData
                      ?.value,
                  onTap: () =>
                      openLibraryPublication(context, ref, publication),
                  onDetails: () =>
                      _showPublicationDetails(context, publication),
                  formatLabel: _formatLabel(context, publication.format),
                  selected: selectedPublicationIds.contains(publication.id),
                  selectionMode: selectionMode,
                  onSelected: () => onSelectionChanged(publication.id),
                  onLongPress: () => onSelectionStarted(publication.id),
                  onSecondaryTapUp: (details) => _showPublicationActionMenu(
                    context: context,
                    ref: ref,
                    publication: publication,
                    collectionId: collectionId,
                    onOpen: () =>
                        openLibraryPublication(context, ref, publication),
                    onDetails: () =>
                        _showPublicationDetails(context, publication),
                    position: _menuPosition(context, details.globalPosition),
                  ),
                );
              }),
            ),
          );
        }
        return SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: pageHorizontalPadding(context),
            vertical: 8,
          ),
          sliver: SliverList.separated(
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[index];
              if (entry.isGroup) return groupWidget(entry, card: false);
              final publication = entry.books.single;
              final progress = ref.watch(
                readingProgressProvider(publication.id),
              );
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPress: () => onSelectionStarted(publication.id),
                onSecondaryTapUp: (details) => _showPublicationActionMenu(
                  context: context,
                  ref: ref,
                  publication: publication,
                  collectionId: collectionId,
                  onOpen: () =>
                      openLibraryPublication(context, ref, publication),
                  onDetails: () =>
                      _showPublicationDetails(context, publication),
                  position: _menuPosition(context, details.globalPosition),
                ),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: selectionMode
                      ? Checkbox(
                          value: selectedPublicationIds.contains(
                            publication.id,
                          ),
                          onChanged: (_) => onSelectionChanged(publication.id),
                        )
                      : SizedBox(
                          width: 36,
                          height: 52,
                          child: PublicationCover(publication: publication),
                        ),
                  title: Text(publication.title),
                  subtitle: _PublicationSubtitle(
                    publication: publication,
                    progress: progress.asData?.value,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_formatLabel(context, publication.format)),
                      if (collectionId != null)
                        IconButton(
                          tooltip: AppLocalizations.of(context)
                              .removeFromCollection,
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () => ref
                              .read(bookCollectionRepositoryProvider)
                              .removePublication(collectionId!, publication.id),
                        ),
                      _PublicationActionsButton(
                        publication: publication,
                        collectionId: collectionId,
                        onOpen: () =>
                            openLibraryPublication(context, ref, publication),
                        onDetails: () =>
                            _showPublicationDetails(context, publication),
                      ),
                    ],
                  ),
                  onTap: selectionMode
                      ? () => onSelectionChanged(publication.id)
                      : () => openLibraryPublication(context, ref, publication),
                ),
              );
            },
            separatorBuilder: (context, index) => const Divider(height: 1),
          ),
        );
      },
    );
  }

  void _showPublicationDetails(BuildContext context, Publication publication) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PublicationDetailsPage(publication: publication),
      ),
    );
  }

  String _formatLabel(BuildContext context, PublicationFormat format) {
    return switch (format) {
      PublicationFormat.comicArchive => 'CBZ',
      PublicationFormat.comicDirectory => 'Comic',
      PublicationFormat.audio => AppLocalizations.of(context).audioTitle,
      PublicationFormat.epub => 'EPUB',
      PublicationFormat.mobi => 'MOBI/KF8',
      PublicationFormat.fb2 => 'FB2',
      PublicationFormat.markdown => 'Markdown',
      PublicationFormat.html => 'HTML',
      PublicationFormat.pdf => 'PDF',
      PublicationFormat.text => 'TXT',
    };
  }
}

class _PublicationCard extends StatelessWidget {
  const _PublicationCard({
    required this.publication,
    this.collectionId,
    required this.progress,
    required this.onTap,
    required this.onDetails,
    required this.formatLabel,
    required this.selected,
    required this.selectionMode,
    required this.onSelected,
    required this.onLongPress,
    required this.onSecondaryTapUp,
  });

  final Publication publication;
  final String? collectionId;
  final ReadingProgress? progress;
  final VoidCallback onTap;
  final VoidCallback onDetails;
  final String formatLabel;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onSelected;
  final VoidCallback onLongPress;
  final ValueChanged<TapUpDetails> onSecondaryTapUp;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: Key('publication-card-${publication.id}'),
      elevation: 0,
      color: selected
          ? Theme.of(context).colorScheme.primaryContainer
          : Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: InkWell(
              onTap: selectionMode ? onSelected : onTap,
              onLongPress: onLongPress,
              onSecondaryTapUp: onSecondaryTapUp,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(
                    aspectRatio: _libraryCoverAspectRatio,
                    child: PublicationCover(
                      key: Key('publication-card-cover-${publication.id}'),
                      publication: publication,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  SizedBox(
                    height: _publicationCardFooterExtent,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Tooltip(
                            message: publication.title,
                            triggerMode: TooltipTriggerMode.manual,
                            child: Text(
                              publication.title,
                              key: Key(
                                'publication-card-title-${publication.id}',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.43,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    [
                                      progress == null
                                          ? formatLabel
                                          : _resumeLabel(context, progress!),
                                      ?_publicationAvailability(
                                        context,
                                        publication,
                                      ),
                                    ].join(' · '),
                                    key: Key(
                                      'publication-card-progress-${publication.id}',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          fontSize: 12,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ),
                                SizedBox.square(
                                  key: Key(
                                    'publication-details-${publication.id}',
                                  ),
                                  dimension: 32,
                                  child: _PublicationActionsButton(
                                    publication: publication,
                                    collectionId: collectionId,
                                    onOpen: onTap,
                                    onDetails: onDetails,
                                    compact: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (selectionMode)
            Positioned(
              left: 4,
              top: 4,
              child: IgnorePointer(
                child: Checkbox(value: selected, onChanged: null),
              ),
            ),
        ],
      ),
    );
  }

  String _resumeLabel(BuildContext context, ReadingProgress progress) {
    final progression = progress.progression;
    if (progression == null || !progression.isFinite) {
      return AppLocalizations.of(context).continueReading;
    }
    return '${(progression.clamp(0.0, 1.0) * 100).round()}%';
  }
}

class _PublicationActionsButton extends ConsumerWidget {
  const _PublicationActionsButton({
    required this.publication,
    this.collectionId,
    required this.onOpen,
    required this.onDetails,
    this.compact = false,
  });

  final Publication publication;
  final String? collectionId;
  final VoidCallback onOpen;
  final VoidCallback onDetails;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      PopupMenuButton<_PublicationAction>(
        tooltip: AppLocalizations.of(context).bookActions,
        icon: const Icon(Icons.more_vert),
        iconSize: compact ? 18 : null,
        style: compact
            ? IconButton.styleFrom(
                padding: EdgeInsets.zero,
                fixedSize: const Size.square(32),
                minimumSize: const Size.square(32),
                foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              )
            : null,
        onSelected: (action) async {
          await _handlePublicationAction(
            context: context,
            ref: ref,
            publication: publication,
            collectionId: collectionId,
            onOpen: onOpen,
            onDetails: onDetails,
            action: action,
          );
        },
        itemBuilder: (context) => _publicationActionMenuItems(
          context,
          publication,
          collectionId: collectionId,
        ),
      );
}

RelativeRect _menuPosition(BuildContext context, Offset globalPosition) {
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  return RelativeRect.fromRect(
    Rect.fromCircle(center: globalPosition, radius: 1),
    Offset.zero & overlay.size,
  );
}

Future<void> _showPublicationActionMenu({
  required BuildContext context,
  required WidgetRef ref,
  required Publication publication,
  required VoidCallback onOpen,
  required VoidCallback onDetails,
  required RelativeRect position,
  String? collectionId,
}) async {
  final action = await showMenu<_PublicationAction>(
    context: context,
    position: position,
    items: _publicationActionMenuItems(
      context,
      publication,
      collectionId: collectionId,
    ),
  );
  if (action == null || !context.mounted) {
    return;
  }
  await _handlePublicationAction(
    context: context,
    ref: ref,
    publication: publication,
    onOpen: onOpen,
    onDetails: onDetails,
    action: action,
    collectionId: collectionId,
  );
}

Future<void> _handlePublicationAction({
  required BuildContext context,
  required WidgetRef ref,
  required Publication publication,
  required VoidCallback onOpen,
  required VoidCallback onDetails,
  required _PublicationAction action,
  String? collectionId,
}) async {
  if (action == _PublicationAction.open) {
    onOpen();
    return;
  }
  if (action == _PublicationAction.details) {
    onDetails();
    return;
  }
  if (action == _PublicationAction.collection) {
    await showCollectionMembershipManager(context, ref, {publication.id});
    return;
  }
  if (action == _PublicationAction.removeFromCollection) {
    await ref
        .read(bookCollectionRepositoryProvider)
        .removePublication(collectionId!, publication.id);
    return;
  }
  if (action == _PublicationAction.repair) {
    await repairLocalPublication(
      context,
      ref,
      publication,
      closePageOnSuccess: false,
    );
    return;
  }
  if (action == _PublicationAction.delete) {
    await confirmPublicationRemoval(
      context,
      ref,
      publication,
      closePageOnSuccess: false,
    );
    return;
  }
  final systemCollectionId = switch (action) {
    _PublicationAction.favorite => SystemBookCollections.favorites,
    _PublicationAction.readLater => SystemBookCollections.readLater,
    _PublicationAction.finished => SystemBookCollections.finished,
    _PublicationAction.collection ||
    _PublicationAction.removeFromCollection ||
    _PublicationAction.repair ||
    _PublicationAction.delete => throw StateError('Handled above.'),
    _PublicationAction.open => throw StateError('Handled above.'),
    _PublicationAction.details => throw StateError('Handled above.'),
  };
  final repository = ref.read(bookCollectionRepositoryProvider);
  final ids = await repository.listPublicationIds(systemCollectionId);
  if (ids.contains(publication.id)) {
    await repository.removePublication(systemCollectionId, publication.id);
  } else {
    await repository.addPublication(systemCollectionId, publication.id);
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).bookAdded(publication.title),
        ),
      ),
    );
  }
}

List<PopupMenuEntry<_PublicationAction>> _publicationActionMenuItems(
  BuildContext context,
  Publication publication, {
  String? collectionId,
}) => [
  if (collectionId != null)
    PopupMenuItem(
      value: _PublicationAction.removeFromCollection,
      child: ListTile(
        leading: Icon(Icons.remove_circle_outline),
        title: Text(AppLocalizations.of(context).removeFromCollection),
      ),
    ),
  PopupMenuItem(
    value: _PublicationAction.open,
    child: ListTile(
      leading: Icon(Icons.menu_book_outlined),
      title: Text(AppLocalizations.of(context).openContinue),
    ),
  ),
  PopupMenuItem(
    value: _PublicationAction.details,
    child: ListTile(
      leading: Icon(Icons.info_outline),
      title: Text(AppLocalizations.of(context).details),
    ),
  ),
  PopupMenuDivider(),
  PopupMenuItem(
    value: _PublicationAction.favorite,
    child: ListTile(
      leading: Icon(Icons.favorite_border),
      title: Text(AppLocalizations.of(context).toggleFavorite),
    ),
  ),
  PopupMenuItem(
    value: _PublicationAction.readLater,
    child: ListTile(
      leading: Icon(Icons.schedule_outlined),
      title: Text(AppLocalizations.of(context).toggleReadLater),
    ),
  ),
  PopupMenuItem(
    value: _PublicationAction.finished,
    child: ListTile(
      leading: Icon(Icons.check_circle_outline),
      title: Text(AppLocalizations.of(context).toggleFinished),
    ),
  ),
  PopupMenuItem(
    value: _PublicationAction.collection,
    child: ListTile(
      leading: Icon(Icons.playlist_add),
      title: Text(AppLocalizations.of(context).addBookToCollection),
    ),
  ),
  if (publication.source.kind == LibrarySourceKind.local)
    PopupMenuItem(
      value: _PublicationAction.repair,
      child: ListTile(
        leading: Icon(Icons.build_outlined),
        title: Text(AppLocalizations.of(context).repairLocalFile),
      ),
    ),
  PopupMenuDivider(),
  PopupMenuItem(
    value: _PublicationAction.delete,
    child: ListTile(
      leading: Icon(Icons.delete_outline),
      title: Text(AppLocalizations.of(context).removeFromLibrary),
    ),
  ),
];

class _PublicationSubtitle extends StatelessWidget {
  const _PublicationSubtitle({
    required this.publication,
    required this.progress,
  });

  final Publication publication;
  final ReadingProgress? progress;

  @override
  Widget build(BuildContext context) {
    final attribution = publication.authors.isEmpty
        ? (publication.source.kind == LibrarySourceKind.local
              ? AppLocalizations.of(context).localLibrary
              : publication.source.name)
        : publication.authors.join(', ');
    final resumeLabel = switch (progress?.locator) {
      ComicPageLocator(:final pageIndex) => AppLocalizations.of(
        context,
      ).resumePageNumber(pageIndex + 1),
      PdfPageLocator(:final pageNumber) => AppLocalizations.of(
        context,
      ).resumePageNumber(pageNumber),
      TextOffsetLocator(:final chapterIndex) => AppLocalizations.of(
        context,
      ).resumeChapterNumber(chapterIndex + 1),
      AudioLocator() => AppLocalizations.of(context).audioPlay,
      EpubCfiLocator() ||
      TextMultiChapterLocator() => AppLocalizations.of(context).continueReading,
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          [
            attribution,
            ?_publicationAvailability(context, publication),
          ].join(' · '),
        ),
        if (resumeLabel != null)
          Text(
            resumeLabel,
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
      ],
    );
  }
}

String? _publicationAvailability(
  BuildContext context,
  Publication publication,
) {
  final l10n = AppLocalizations.of(context);
  if (publication.source.kind == LibrarySourceKind.local) {
    return publication.assets.any(
              (a) => a.location.scheme == 'fbooks-direct',
            ) &&
            !publication.assets.any((a) => a.kind.isReadableLocalFile)
        ? l10n.sourceOnlineAvailable
        : null;
  }
  if (publication.assets.any((asset) => asset.kind.isReadableLocalFile)) {
    return l10n.sourceDownloaded;
  }
  return publication.assets.any(
        (asset) => asset.kind == PublicationAssetKind.remoteContent,
      )
      ? l10n.sourceOnlineAvailable
      : l10n.sourceNotDownloaded;
}
