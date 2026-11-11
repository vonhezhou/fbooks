import 'dart:io';
import 'dart:ui' as ui;

import 'package:fbooks/domain/publication/publication_asset.dart';

import 'package:fbooks/features/collections/presentation/collection_label.dart';
import 'package:fbooks/l10n/app_localizations.dart';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/features/collections/presentation/collection_membership_manager.dart';
import 'package:fbooks/features/reader/presentation/comic_reader_page.dart';
import 'package:fbooks/features/reader/presentation/pdf_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

const _collectionCardFooterExtent = 96.0;

/// The collection library mirrors the playlist-style Figma screen, while using
/// the user's real publications and durable local memberships.
class CollectionsPage extends ConsumerWidget {
  const CollectionsPage({super.key, this.onCollectionSelected});

  final ValueChanged<BookCollection>? onCollectionSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customCollections = ref.watch(bookCollectionsProvider);
    return customCollections.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) => Center(
        child: Text(
          AppLocalizations.of(context)
              .unableToLoadCollections(error.toString()),
        ),
      ),
      data: (custom) => _CollectionsView(
        customCollections: custom,
        onCollectionSelected:
            onCollectionSelected ??
            (collection) => openBookCollection(context, collection),
      ),
    );
  }
}

class _CollectionsView extends ConsumerWidget {
  const _CollectionsView({
    required this.customCollections,
    required this.onCollectionSelected,
  });

  final List<BookCollection> customCollections;
  final ValueChanged<BookCollection> onCollectionSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final horizontal = pageHorizontalPadding(context);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 0),
          sliver: SliverList.list(
            children: [
              for (final collection in SystemBookCollections.all)
                _SystemCollectionTile(
                  collection: collection,
                  onTap: () => onCollectionSelected(collection),
                ),
            ],
          ),
        ),
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 16),
          sliver: SliverToBoxAdapter(
            child: Row(
              key: const Key('collection-overview-heading'),
              children: [
                Expanded(
                  child: Text(
                    AppLocalizations.of(context)
                        .createdCollections(customCollections.length),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: AppLocalizations.of(context).newCollection,
                  onPressed: () => _showCollectionEditor(context, ref),
                  icon: const Icon(Icons.add, size: 20),
                ),
              ],
            ),
          ),
        ),
        if (customCollections.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyCollections(
              onCreate: () => _showCollectionEditor(context, ref),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 80),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) {
                final columns = (constraints.crossAxisExtent / 220)
                    .floor()
                    .clamp(2, 8);
                final tileWidth =
                    (constraints.crossAxisExtent - 16 * (columns - 1)) /
                    columns;
                return SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _CollectionCard(
                      collection: customCollections[index],
                      onTap: () =>
                          onCollectionSelected(customCollections[index]),
                    ),
                    childCount: customCollections.length,
                  ),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisExtent: tileWidth + _collectionCardFooterExtent,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _SystemCollectionTile extends ConsumerWidget {
  const _SystemCollectionTile({required this.collection, required this.onTap});

  final BookCollection collection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(collectionPublicationIdsProvider(collection.id));
    final icon = switch (collection.id) {
      SystemBookCollections.readLater => Icons.schedule_outlined,
      SystemBookCollections.favorites => Icons.favorite_border,
      SystemBookCollections.finished => Icons.check_circle_outline,
      _ => Icons.collections_bookmark_outlined,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        key: Key('system-collection-${collection.id}'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minLeadingWidth: 24,
        leading: Icon(
          icon,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        title: Text(
          collectionLabel(context, collection),
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w500),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${ids.asData?.value.length ?? 0}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

class _CollectionCard extends ConsumerWidget {
  const _CollectionCard({required this.collection, required this.onTap});

  final BookCollection collection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(collectionPublicationIdsProvider(collection.id));
    return Card(
      key: Key('collection-card-${collection.id}'),
      color: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: InkWell(
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: _CollectionCover(
                      collection: collection,
                      size: double.infinity,
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                  SizedBox(
                    height: _collectionCardFooterExtent,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            collectionLabel(context, collection),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppLocalizations.of(context)
                                .booksCount(ids.asData?.value.length ?? 0),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatDate(context, collection.createdAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontSize: 10.4,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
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
          Positioned(
            top: 6,
            right: 6,
            child: PopupMenuButton<_CollectionAction>(
              tooltip: AppLocalizations.of(context).collectionActions,
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: .4),
                foregroundColor: Colors.white,
                fixedSize: const Size.square(28),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onSelected: (action) =>
                  _handleCollectionAction(context, ref, collection, action),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _CollectionAction.edit,
                  child: Text(AppLocalizations.of(context).edit),
                ),
                PopupMenuItem(
                  value: _CollectionAction.delete,
                  child: Text(AppLocalizations.of(context).delete),
                ),
              ],
              icon: const Icon(Icons.more_vert, size: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class BookCollectionDetailPage extends ConsumerWidget {
  const BookCollectionDetailPage({super.key, required this.collection});

  final BookCollection collection;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: const DesktopWindowCaption(),
    body: BookCollectionDetailContent(collection: collection),
  );
}

/// Renders a collection inside either a standalone route or the desktop shell.
class BookCollectionDetailContent extends ConsumerStatefulWidget {
  const BookCollectionDetailContent({
    super.key,
    required this.collection,
    this.showAppBar = true,
    this.desktopLayout,
    this.onBack,
  });

  final BookCollection collection;
  final bool showAppBar;
  final bool? desktopLayout;
  final VoidCallback? onBack;

  @override
  ConsumerState<BookCollectionDetailContent> createState() =>
      _BookCollectionDetailContentState();
}

enum _CollectionViewMode { cards, list }

enum _CollectionSort { title, author, added }

class _BookCollectionDetailContentState
    extends ConsumerState<BookCollectionDetailContent> {
  var _viewMode = _CollectionViewMode.cards;
  var _sort = _CollectionSort.title;
  var _descending = false;
  var _selectionMode = false;
  final _selectedIds = <PublicationId>{};

  @override
  Widget build(BuildContext context) {
    final publications = ref.watch(libraryPublicationsProvider);
    final memberIds = ref.watch(
      collectionPublicationIdsProvider(widget.collection.id),
    );
    return publications.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) => Center(
        child: Text(
          AppLocalizations.of(context).unableToLoadCollection(error.toString()),
        ),
      ),
      data: (allPublications) {
        final ids = memberIds.asData?.value ?? const <PublicationId>[];
        final byId = {
          for (final publication in allPublications)
            publication.id: publication,
        };
        final books = ids
            .map((id) => byId[id])
            .whereType<Publication>()
            .toList();
        int compare(Publication left, Publication right) => switch (_sort) {
          _CollectionSort.title => left.title.toLowerCase().compareTo(
            right.title.toLowerCase(),
          ),
          _CollectionSort.author =>
            (left.authors.isEmpty ? '' : left.authors.first)
                .toLowerCase()
                .compareTo(
                  (right.authors.isEmpty ? '' : right.authors.first)
                      .toLowerCase(),
                ),
          _CollectionSort.added => (left.addedAt ?? DateTime(0)).compareTo(
            right.addedAt ?? DateTime(0),
          ),
        };
        books.sort(
          (left, right) =>
              _descending ? -compare(left, right) : compare(left, right),
        );
        return _CollectionDetailView(
          collection: widget.collection,
          books: books,
          allPublications: allPublications,
          showAppBar: widget.showAppBar,
          onBack: widget.onBack,
          desktopLayout: widget.desktopLayout,
          viewMode: _viewMode,
          sort: _sort,
          descending: _descending,
          onViewModeChanged: (value) => setState(() => _viewMode = value),
          onSortChanged: (value) => setState(() => _sort = value),
          onDescendingChanged: (value) => setState(() => _descending = value),
          selectionMode: _selectionMode,
          selectedIds: _selectedIds,
          onSelectionModeChanged: (value) => setState(() {
            _selectionMode = value;
            if (!value) _selectedIds.clear();
          }),
          onSelectionChanged: (id) => setState(() {
            if (!_selectedIds.add(id)) _selectedIds.remove(id);
          }),
          onSelectAll: () => setState(
            () => _selectedIds
              ..clear()
              ..addAll(books.map((book) => book.id)),
          ),
        );
      },
    );
  }
}

class _CollectionDetailView extends ConsumerWidget {
  const _CollectionDetailView({
    required this.collection,
    required this.books,
    required this.allPublications,
    required this.showAppBar,
    required this.onBack,
    required this.desktopLayout,
    required this.viewMode,
    required this.sort,
    required this.descending,
    required this.onViewModeChanged,
    required this.onSortChanged,
    required this.onDescendingChanged,
    required this.selectionMode,
    required this.selectedIds,
    required this.onSelectionModeChanged,
    required this.onSelectionChanged,
    required this.onSelectAll,
  });

  final BookCollection collection;
  final List<Publication> books;
  final List<Publication> allPublications;
  final bool showAppBar;
  final VoidCallback? onBack;
  final bool? desktopLayout;
  final _CollectionViewMode viewMode;
  final _CollectionSort sort;
  final bool descending;
  final ValueChanged<_CollectionViewMode> onViewModeChanged;
  final ValueChanged<_CollectionSort> onSortChanged;
  final ValueChanged<bool> onDescendingChanged;
  final bool selectionMode;
  final Set<PublicationId> selectedIds;
  final ValueChanged<bool> onSelectionModeChanged;
  final ValueChanged<PublicationId> onSelectionChanged;
  final VoidCallback onSelectAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, constraints) {
      final desktop = desktopLayout ?? MediaQuery.sizeOf(context).width >= 1200;
      return _buildScrollView(context, ref, desktop: desktop);
    },
  );

  Widget _buildScrollView(
    BuildContext context,
    WidgetRef ref, {
    required bool desktop,
  }) {
    final canStartReading = books.any(_isReadable);
    return CustomScrollView(
      slivers: [
        if (showAppBar)
          SliverAppBar(
            pinned: true,
            leading: onBack == null ? null : BackButton(onPressed: onBack),
            toolbarHeight: desktop ? 64 : kToolbarHeight,
            title: Text(collectionLabel(context, collection)),
          ),
        SliverToBoxAdapter(
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 48, sigmaY: 48),
                  child: _CollectionCover(
                    collection: collection,
                    size: double.infinity,
                    borderRadius: BorderRadius.zero,
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.black.withValues(alpha: .45),
                        Colors.black.withValues(alpha: .72),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                key: desktop
                    ? const Key('collection-detail-desktop-content')
                    : const Key('collection-detail-compact-content'),
                padding: EdgeInsets.fromLTRB(
                  pageHorizontalPadding(context),
                  desktop ? 32 : 56,
                  pageHorizontalPadding(context),
                  24,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = desktop;
                    final cover = _CollectionCover(
                      collection: collection,
                      size: isWide ? 196 : 156,
                    );
                    final details = _CollectionDetails(
                      collection: collection,
                      bookCount: books.length,
                      centered: !isWide,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              cover,
                              const SizedBox(width: 24),
                              Expanded(child: details),
                            ],
                          )
                        else
                          Column(
                            children: [
                              cover,
                              const SizedBox(height: 16),
                              details,
                            ],
                          ),
                        const SizedBox(height: 20),
                        IconButtonTheme(
                          data: IconButtonThemeData(
                            style: IconButton.styleFrom(
                              foregroundColor: Colors.white70,
                            ),
                          ),
                          child: Wrap(
                            alignment: isWide
                                ? WrapAlignment.start
                                : WrapAlignment.center,
                            spacing: 12,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              FilledButton.icon(
                                onPressed: canStartReading
                                    ? () => _openFirstReadable(context, books)
                                    : null,
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFF1C1B1F),
                                ),
                                icon: const Icon(Icons.menu_book_outlined),
                                label: Text(
                                  AppLocalizations.of(context).startReading,
                                ),
                              ),
                              IconButton(
                                tooltip: selectionMode
                                    ? AppLocalizations.of(context).doneSelecting
                                    : AppLocalizations.of(context).selectBooks,
                                onPressed: () =>
                                    onSelectionModeChanged(!selectionMode),
                                icon: Icon(
                                  selectionMode ? Icons.close : Icons.checklist,
                                ),
                              ),
                              if (selectionMode)
                                TextButton(
                                  onPressed: onSelectAll,
                                  child: Text(
                                    AppLocalizations.of(context).selectAll,
                                  ),
                                ),
                              if (selectionMode)
                                IconButton(
                                  tooltip: AppLocalizations.of(context)
                                      .manageCollections,
                                  onPressed: selectedIds.isEmpty
                                      ? null
                                      : () => showCollectionMembershipManager(
                                          context,
                                          ref,
                                          selectedIds,
                                        ),
                                  icon: const Icon(Icons.playlist_add),
                                ),
                              if (selectionMode)
                                IconButton(
                                  tooltip: AppLocalizations.of(context)
                                      .removeSelectedBooks,
                                  onPressed: selectedIds.isEmpty
                                      ? null
                                      : () async {
                                          final repository = ref.read(
                                            bookCollectionRepositoryProvider,
                                          );
                                          for (final id in selectedIds) {
                                            await repository.removePublication(
                                              collection.id,
                                              id,
                                            );
                                          }
                                          onSelectionModeChanged(false);
                                        },
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                              PopupMenuButton<_CollectionSort>(
                                tooltip: AppLocalizations.of(context).sortBooks,
                                initialValue: sort,
                                onSelected: onSortChanged,
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    value: _CollectionSort.title,
                                    child: Text(
                                      AppLocalizations.of(context).sortTitle,
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: _CollectionSort.author,
                                    child: Text(
                                      AppLocalizations.of(context).sortAuthor,
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: _CollectionSort.added,
                                    child: Text(
                                      AppLocalizations.of(context).sortAdded,
                                    ),
                                  ),
                                ],
                              ),
                              IconButton(
                                tooltip: descending
                                    ? AppLocalizations.of(context).ascending
                                    : AppLocalizations.of(context).descending,
                                onPressed: () =>
                                    onDescendingChanged(!descending),
                                icon: Icon(
                                  descending ? Icons.south : Icons.north,
                                ),
                              ),
                              IconButton(
                                tooltip: viewMode == _CollectionViewMode.cards
                                    ? AppLocalizations.of(context).showList
                                    : AppLocalizations.of(context).showCards,
                                onPressed: () => onViewModeChanged(
                                  viewMode == _CollectionViewMode.cards
                                      ? _CollectionViewMode.list
                                      : _CollectionViewMode.cards,
                                ),
                                icon: Icon(
                                  viewMode == _CollectionViewMode.cards
                                      ? Icons.view_list_outlined
                                      : Icons.grid_view_outlined,
                                ),
                              ),
                              IconButton(
                                tooltip: AppLocalizations.of(context).addBooks,
                                onPressed: () => _showMembershipEditor(
                                  context,
                                  ref,
                                  collection,
                                  allPublications,
                                  books.map((book) => book.id).toSet(),
                                ),
                                icon: const Icon(Icons.library_add_outlined),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final horizontal = pageHorizontalPadding(context);
            final spacing = horizontal;
            final columns =
                ((constraints.crossAxisExtent - horizontal * 2 + spacing) /
                        (150 + spacing))
                    .floor()
                    .clamp(2, 12);
            final tileWidth =
                (constraints.crossAxisExtent -
                    horizontal * 2 -
                    spacing * (columns - 1)) /
                columns;
            return SliverPadding(
              padding: EdgeInsets.fromLTRB(horizontal, 24, horizontal, 36),
              sliver: books.isEmpty
                  ? SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyCollectionDetail(
                        onAdd: () => _showMembershipEditor(
                          context,
                          ref,
                          collection,
                          allPublications,
                          const {},
                        ),
                      ),
                    )
                  : viewMode == _CollectionViewMode.cards && !selectionMode
                  ? SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _BookCard(book: books[index]),
                        childCount: books.length,
                      ),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisExtent: tileWidth / (3 / 4) + 72,
                        mainAxisSpacing: spacing,
                        crossAxisSpacing: spacing,
                      ),
                    )
                  : SliverList.separated(
                      itemCount: books.length,
                      itemBuilder: (context, index) {
                        final book = books[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: selectionMode
                              ? Checkbox(
                                  value: selectedIds.contains(book.id),
                                  onChanged: (_) => onSelectionChanged(book.id),
                                )
                              : SizedBox(
                                  width: 36,
                                  height: 52,
                                  child: PublicationCover(publication: book),
                                ),
                          title: Text(book.title),
                          subtitle: Text(
                            book.authors.isEmpty
                                ? _formatName(context, book.format)
                                : book.authors.join(', '),
                          ),
                          trailing: IconButton(
                            tooltip: AppLocalizations.of(context)
                                .removeFromCollection,
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () => ref
                                .read(bookCollectionRepositoryProvider)
                                .removePublication(collection.id, book.id),
                          ),
                          onTap: selectionMode
                              ? () => onSelectionChanged(book.id)
                              : _isReadable(book)
                              ? () => _openPublication(context, book)
                              : null,
                        );
                      },
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1),
                    ),
            );
          },
        ),
      ],
    );
  }
}

class _CollectionDetails extends StatelessWidget {
  const _CollectionDetails({
    required this.collection,
    required this.bookCount,
    required this.centered,
  });

  final BookCollection collection;
  final int bookCount;
  final bool centered;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: centered
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    children: [
      Text(
        collection.kind == BookCollectionKind.system
            ? AppLocalizations.of(context).systemCollection
            : AppLocalizations.of(context).customCollection,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: Colors.white70, letterSpacing: 1.5),
      ),
      const SizedBox(height: 4),
      Text(
        collectionLabel(context, collection),
        textAlign: centered ? TextAlign.center : TextAlign.start,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          color: Colors.white,
          fontSize: centered ? 24 : 34,
          fontWeight: FontWeight.w800,
          height: 1.15,
        ),
      ),
      if (collection.description case final description?) ...[
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Text(
            description,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14,
              height: 1.6,
            ),
          ),
        ),
      ],
      const SizedBox(height: 8),
      Text(
        collection.kind == BookCollectionKind.system
            ? AppLocalizations.of(context).booksCount(bookCount)
            : AppLocalizations.of(context).collectionBooksCreated(
                bookCount,
                _formatDate(context, collection.createdAt),
              ),
        textAlign: centered ? TextAlign.center : TextAlign.start,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Colors.white70),
      ),
    ],
  );
}

class _BookCard extends StatelessWidget {
  const _BookCard({required this.book});

  final Publication book;

  @override
  Widget build(BuildContext context) => Card(
    key: Key('collection-book-${book.id}'),
    color: Colors.transparent,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: _isReadable(book) ? () => _openPublication(context, book) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 3 / 4,
            child: PublicationCover(
              publication: book,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 3),
                Text(
                  book.authors.isEmpty
                      ? _formatName(context, book.format)
                      : book.authors.join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _CollectionCover extends ConsumerWidget {
  const _CollectionCover({
    required this.collection,
    required this.size,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  final BookCollection collection;
  final double size;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids =
        ref
            .watch(collectionPublicationIdsProvider(collection.id))
            .asData
            ?.value ??
        const <PublicationId>[];
    final publications =
        ref.watch(libraryPublicationsProvider).asData?.value ??
        const <Publication>[];
    final byId = {for (final book in publications) book.id: book};
    // 固定按成员顺序选封面，切换详情页排序时保持书单封面稳定。
    final book = ids
        .map((id) => byId[id])
        .whereType<Publication>()
        .where(
          (book) =>
              book.coverUri != null ||
              book.assets.any(
                (asset) => asset.kind == PublicationAssetKind.coverImage,
              ),
        )
        .firstOrNull;
    final explicitCover = collection.coverUri;
    final colors = switch (collection.id) {
      SystemBookCollections.readLater => const [
        Color(0xFF244D61),
        Color(0xFF82BBB0),
      ],
      SystemBookCollections.favorites => const [
        Color(0xFF703F61),
        Color(0xFFE5A18F),
      ],
      SystemBookCollections.finished => const [
        Color(0xFF255349),
        Color(0xFFA5BE80),
      ],
      _ => [
        Theme.of(context).colorScheme.primary,
        Theme.of(context).colorScheme.primaryContainer,
      ],
    };
    final icon = switch (collection.id) {
      SystemBookCollections.readLater => Icons.schedule_rounded,
      SystemBookCollections.favorites => Icons.favorite_rounded,
      SystemBookCollections.finished => Icons.task_alt_rounded,
      _ => Icons.collections_bookmark_outlined,
    };
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -28,
            bottom: -36,
            child: Icon(
              icon,
              size: 180,
              color: Colors.white.withValues(alpha: .10),
            ),
          ),
          Center(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .14),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: .25)),
              ),
              child: Icon(icon, size: 48, color: Colors.white),
            ),
          ),
        ],
      ),
    );
    Widget cover = fallback;
    if (explicitCover != null) {
      final ImageProvider<Object>? image = switch (explicitCover.scheme) {
        'file' => FileImage(File.fromUri(explicitCover)),
        'http' || 'https' => NetworkImage(explicitCover.toString()),
        _ => null,
      };
      if (image != null) {
        cover = Image(
          image: image,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        );
      }
    } else if (collection.kind == BookCollectionKind.custom && book != null) {
      cover = PublicationCover(
        key: Key('collection-cover-book-${collection.id}-${book.id}'),
        publication: book,
        borderRadius: BorderRadius.zero,
      );
    }
    return SizedBox(
      width: size.isFinite ? size : null,
      height: size.isFinite ? size : null,
      child: ClipRRect(borderRadius: borderRadius, child: cover),
    );
  }
}

class _EmptyCollections extends StatelessWidget {
  const _EmptyCollections({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_awesome_mosaic_outlined, size: 56),
          const SizedBox(height: 14),
          Text(
            AppLocalizations.of(context).makeCollection,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            AppLocalizations.of(context).makeCollectionDescription,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: onCreate,
            child: Text(AppLocalizations.of(context).createCollection),
          ),
        ],
      ),
    ),
  );
}

class _EmptyCollectionDetail extends StatelessWidget {
  const _EmptyCollectionDetail({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.menu_book_outlined, size: 56),
        const SizedBox(height: 14),
        Text(
          AppLocalizations.of(context).noCollectionBooks,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        Text(
          AppLocalizations.of(context).noCollectionBooksDescription,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: Text(AppLocalizations.of(context).addBooks),
        ),
      ],
    ),
  );
}

enum _CollectionAction { edit, delete }

Future<void> _handleCollectionAction(
  BuildContext context,
  WidgetRef ref,
  BookCollection collection,
  _CollectionAction action,
) async {
  switch (action) {
    case _CollectionAction.edit:
      await _showCollectionEditor(context, ref, collection: collection);
    case _CollectionAction.delete:
      final delete = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppLocalizations.of(context).deleteCollectionTitle),
          content: Text(
            AppLocalizations.of(context)
                .deleteCollectionDescription(collection.name),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(AppLocalizations.of(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(AppLocalizations.of(context).delete),
            ),
          ],
        ),
      );
      if (delete == true) {
        await ref.read(bookCollectionRepositoryProvider).delete(collection.id);
      }
  }
}

Future<void> _showCollectionEditor(
  BuildContext context,
  WidgetRef ref, {
  BookCollection? collection,
}) async {
  final nameController = TextEditingController(text: collection?.name);
  final descriptionController = TextEditingController(
    text: collection?.description,
  );
  final result = await showDialog<(String, String?)>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        collection == null
            ? AppLocalizations.of(context).newCollection
            : AppLocalizations.of(context).editCollection,
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context).name,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: descriptionController,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context).optionalDescription,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppLocalizations.of(context).cancel),
        ),
        FilledButton(
          onPressed: () {
            final name = nameController.text.trim();
            if (name.isNotEmpty) {
              final description = descriptionController.text.trim();
              Navigator.pop(context, (
                name,
                description.isEmpty ? null : description,
              ));
            }
          },
          child: Text(
            collection == null
                ? AppLocalizations.of(context).create
                : AppLocalizations.of(context).save,
          ),
        ),
      ],
    ),
  );
  nameController.dispose();
  descriptionController.dispose();
  if (result == null) {
    return;
  }
  final now = DateTime.now();
  await ref
      .read(bookCollectionRepositoryProvider)
      .save(
        BookCollection(
          id: collection?.id ?? const Uuid().v4(),
          name: result.$1,
          description: result.$2,
          kind: BookCollectionKind.custom,
          createdAt: collection?.createdAt ?? now,
          updatedAt: now,
          coverUri: collection?.coverUri,
        ),
      );
}

Future<void> _showMembershipEditor(
  BuildContext context,
  WidgetRef ref,
  BookCollection collection,
  List<Publication> allBooks,
  Set<PublicationId> selected,
) async {
  final nextSelection = {...selected};
  final result = await showDialog<Set<PublicationId>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(AppLocalizations.of(context).editBooks),
        content: SizedBox(
          width: 440,
          height: 420,
          child: allBooks.isEmpty
              ? Center(
                  child: Text(AppLocalizations.of(context).importBookFirst),
                )
              : ListView(
                  children: [
                    for (final book in allBooks)
                      CheckboxListTile(
                        value: nextSelection.contains(book.id),
                        onChanged: (selected) => setDialogState(() {
                          if (selected ?? false) {
                            nextSelection.add(book.id);
                          } else {
                            nextSelection.remove(book.id);
                          }
                        }),
                        title: Text(book.title),
                        subtitle: Text(
                          book.authors.isEmpty
                              ? _formatName(context, book.format)
                              : book.authors.join(', '),
                        ),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, nextSelection),
            child: Text(AppLocalizations.of(context).save),
          ),
        ],
      ),
    ),
  );
  if (result == null) {
    return;
  }
  final repository = ref.read(bookCollectionRepositoryProvider);
  for (final id in selected.difference(result)) {
    await repository.removePublication(collection.id, id);
  }
  for (final id in result.difference(selected)) {
    await repository.addPublication(collection.id, id);
  }
}

void openBookCollection(BuildContext context, BookCollection collection) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => BookCollectionDetailPage(collection: collection),
    ),
  );
}

void _openFirstReadable(BuildContext context, List<Publication> books) {
  final book = books.where(_isReadable).firstOrNull;
  if (book != null) {
    _openPublication(context, book);
  }
}

bool _isReadable(Publication publication) => switch (publication.format) {
  PublicationFormat.comicArchive ||
  PublicationFormat.comicDirectory ||
  PublicationFormat.epub ||
  PublicationFormat.pdf ||
  PublicationFormat.text => true,
};

void _openPublication(BuildContext context, Publication publication) {
  final page = switch (publication.format) {
    PublicationFormat.comicArchive || PublicationFormat.comicDirectory =>
      ComicReaderPage(publicationId: publication.id, title: publication.title),
    PublicationFormat.epub || PublicationFormat.text => FlowReaderPage(
      publicationId: publication.id,
      title: publication.title,
    ),
    PublicationFormat.pdf => PdfReaderPage(
      publicationId: publication.id,
      title: publication.title,
    ),
  };
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (context) => page));
}

String _formatDate(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatMediumDate(date.toLocal());

String _formatName(BuildContext context, PublicationFormat format) =>
    switch (format) {
      PublicationFormat.comicArchive || PublicationFormat.comicDirectory =>
        AppLocalizations.of(context).comicFormat,
      PublicationFormat.epub => 'EPUB',
      PublicationFormat.text => AppLocalizations.of(context).textFormat,
      PublicationFormat.pdf => 'PDF',
    };
