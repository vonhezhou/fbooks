import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

enum PublicationSourceFilter {
  all,
  local,
  opds,
  mansou;

  String label(AppLocalizations l10n) => switch (this) {
    all => l10n.allSources,
    local => l10n.localSource,
    opds => l10n.opdsSource,
    mansou => 'Mansou',
  };
}

enum PublicationFormatFilter {
  all,
  comic,
  ebook,
  audio,
  epub,
  pdf,
  mobi,
  fb2,
  markdown,
  html,
  text;

  String label(AppLocalizations l10n) => switch (this) {
    all => l10n.allFormats,
    comic => l10n.comicFormat,
    ebook => l10n.ebookFormat,
    audio => l10n.audioTitle,
    epub => l10n.epubFormat,
    pdf => 'PDF',
    mobi => 'MOBI/KF8',
    fb2 => 'FB2',
    markdown => 'Markdown',
    html => 'HTML',
    text => l10n.textFormat,
  };
}

enum PublicationSort {
  title,
  author,
  lastRead,
  added,
  rating;

  String label(AppLocalizations l10n) => switch (this) {
    title => l10n.sortTitle,
    author => l10n.sortAuthor,
    lastRead => l10n.lastOpened,
    added => l10n.sortAdded,
    rating => l10n.sortRating,
  };
}

enum PublicationViewMode { cards, list }

List<Publication> filterPublications(
  Iterable<Publication> publications, {
  String query = '',
  PublicationSourceFilter sourceFilter = PublicationSourceFilter.all,
  PublicationFormatFilter formatFilter = PublicationFormatFilter.all,
  PublicationSort sort = PublicationSort.title,
  bool sortDescending = false,
}) {
  final normalizedQuery = query.trim().toLowerCase();
  final filtered = publications.where((publication) {
    final matchesQuery =
        normalizedQuery.isEmpty ||
        publication.title.toLowerCase().contains(normalizedQuery) ||
        (publication.series?.toLowerCase().contains(normalizedQuery) ??
            false) ||
        publication.authors.any(
          (author) => author.toLowerCase().contains(normalizedQuery),
        );
    final matchesSource = switch (sourceFilter) {
      PublicationSourceFilter.all => true,
      PublicationSourceFilter.local =>
        publication.source.kind == LibrarySourceKind.local,
      PublicationSourceFilter.opds =>
        publication.source.kind == LibrarySourceKind.opds,
      PublicationSourceFilter.mansou =>
        publication.source.kind == LibrarySourceKind.mansou,
    };
    final matchesFormat = switch (formatFilter) {
      PublicationFormatFilter.all => true,
      PublicationFormatFilter.comic =>
        publication.format == PublicationFormat.comicArchive ||
            publication.format == PublicationFormat.comicDirectory,
      PublicationFormatFilter.ebook =>
        publication.format == PublicationFormat.epub ||
            publication.format == PublicationFormat.mobi ||
            publication.format == PublicationFormat.fb2 ||
            publication.format == PublicationFormat.markdown ||
            publication.format == PublicationFormat.html ||
            publication.format == PublicationFormat.pdf ||
            publication.format == PublicationFormat.text,
      PublicationFormatFilter.audio =>
        publication.format == PublicationFormat.audio,
      PublicationFormatFilter.epub =>
        publication.format == PublicationFormat.epub,
      PublicationFormatFilter.pdf =>
        publication.format == PublicationFormat.pdf,
      PublicationFormatFilter.markdown =>
        publication.format == PublicationFormat.markdown,
      PublicationFormatFilter.html =>
        publication.format == PublicationFormat.html,
      PublicationFormatFilter.fb2 =>
        publication.format == PublicationFormat.fb2,
      PublicationFormatFilter.mobi =>
        publication.format == PublicationFormat.mobi,
      PublicationFormatFilter.text =>
        publication.format == PublicationFormat.text,
    };
    return matchesQuery && matchesSource && matchesFormat;
  }).toList();
  int compareText(String left, String right) =>
      left.toLowerCase().compareTo(right.toLowerCase());
  int compareDate(DateTime? left, DateTime? right) {
    if (left == null && right == null) return 0;
    if (left == null) return 1;
    if (right == null) return -1;
    return left.compareTo(right);
  }

  filtered.sort((left, right) {
    if (sort == PublicationSort.rating &&
        (left.rating == null || right.rating == null)) {
      if (left.rating != null) return -1;
      if (right.rating != null) return 1;
    }
    final result = switch (sort) {
      PublicationSort.rating => (left.rating ?? 0).compareTo(right.rating ?? 0),
      PublicationSort.title => compareText(left.title, right.title),
      PublicationSort.author => compareText(
        left.authors.isEmpty ? '' : left.authors.first,
        right.authors.isEmpty ? '' : right.authors.first,
      ),
      PublicationSort.lastRead => compareDate(
        left.lastReadAt,
        right.lastReadAt,
      ),
      PublicationSort.added => compareDate(left.addedAt, right.addedAt),
    };
    final ordered = sortDescending ? -result : result;
    return ordered != 0 ? ordered : compareText(left.title, right.title);
  });
  return filtered;
}

class PublicationBrowserControls extends StatelessWidget {
  const PublicationBrowserControls({
    super.key,
    required this.sourceFilter,
    required this.formatFilter,
    required this.sort,
    required this.sortDescending,
    required this.viewMode,
    required this.onSourceFilterChanged,
    required this.onFormatFilterChanged,
    required this.onSortChanged,
    required this.onSortDescendingChanged,
    required this.onViewModeChanged,
    required this.onSelectionModeChanged,
    this.selectionMode = false,
    this.groupBooksBySeries = false,
    this.onBookGroupingChanged,
    this.compactGrouping = false,
    this.availableSources = const [],
    this.selectedSourceId,
    this.onSourceIdChanged,
  });

  final List<LibrarySource> availableSources;
  final String? selectedSourceId;
  final ValueChanged<String?>? onSourceIdChanged;
  final PublicationSourceFilter sourceFilter;
  final PublicationFormatFilter formatFilter;
  final PublicationSort sort;
  final bool sortDescending;
  final PublicationViewMode viewMode;
  final bool selectionMode;
  final bool groupBooksBySeries;
  final bool compactGrouping;
  final ValueChanged<bool>? onBookGroupingChanged;
  final ValueChanged<PublicationSourceFilter> onSourceFilterChanged;
  final ValueChanged<PublicationFormatFilter> onFormatFilterChanged;
  final ValueChanged<PublicationSort> onSortChanged;
  final ValueChanged<bool> onSortDescendingChanged;
  final ValueChanged<PublicationViewMode> onViewModeChanged;
  final ValueChanged<bool> onSelectionModeChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        MenuAnchor(
          menuChildren: [
            if (compactGrouping && onBookGroupingChanged != null)
              MenuItemButton(
                key: const Key('library-book-grouping-menu'),
                onPressed: () => onBookGroupingChanged!(!groupBooksBySeries),
                leadingIcon: Icon(
                  groupBooksBySeries
                      ? Icons.menu_book_outlined
                      : Icons.library_books_outlined,
                ),
                child: Text(
                  groupBooksBySeries
                      ? AppLocalizations.of(context).showIndividualBooks
                      : AppLocalizations.of(context).groupBooksBySeries,
                ),
              ),
            SubmenuButton(
              menuChildren: [
                if (onSourceIdChanged != null) ...[
                  RadioMenuButton<String>(
                    value: '',
                    groupValue: selectedSourceId ?? '',
                    onChanged: (_) => onSourceIdChanged!(null),
                    child: Text(AppLocalizations.of(context).allSources),
                  ),
                  for (final source in availableSources)
                    RadioMenuButton<String>(
                      value: source.id,
                      groupValue: selectedSourceId,
                      onChanged: (value) => onSourceIdChanged!(value),
                      child: Text(
                        source.kind == LibrarySourceKind.local
                            ? AppLocalizations.of(context).sourceLocal
                            : source.name,
                      ),
                    ),
                ] else
                  for (final value in PublicationSourceFilter.values)
                    RadioMenuButton(
                      value: value,
                      groupValue: sourceFilter,
                      onChanged: (value) => onSourceFilterChanged(value!),
                      child: Text(value.label(AppLocalizations.of(context))),
                    ),
              ],
              child: Text(AppLocalizations.of(context).sourceLabel),
            ),
            SubmenuButton(
              menuChildren: [
                for (final value in PublicationFormatFilter.values)
                  RadioMenuButton(
                    value: value,
                    groupValue: formatFilter,
                    onChanged: (value) => onFormatFilterChanged(value!),
                    child: Text(value.label(AppLocalizations.of(context))),
                  ),
              ],
              child: Text(AppLocalizations.of(context).formatLabel),
            ),
            const Divider(),
            SubmenuButton(
              menuChildren: [
                for (final value in PublicationSort.values)
                  RadioMenuButton(
                    value: value,
                    groupValue: sort,
                    onChanged: (value) => onSortChanged(value!),
                    child: Text(value.label(AppLocalizations.of(context))),
                  ),
              ],
              child: Text(AppLocalizations.of(context).sortBy),
            ),
            RadioMenuButton(
              value: false,
              groupValue: sortDescending,
              onChanged: (value) => onSortDescendingChanged(value!),
              child: Text(AppLocalizations.of(context).ascending),
            ),
            RadioMenuButton(
              value: true,
              groupValue: sortDescending,
              onChanged: (value) => onSortDescendingChanged(value!),
              child: Text(AppLocalizations.of(context).descending),
            ),
          ],
          builder: (context, controller, child) => IconButton(
            tooltip: AppLocalizations.of(context).filterAndSort,
            onPressed: () =>
                controller.isOpen ? controller.close() : controller.open(),
            icon: const Icon(Icons.tune),
          ),
        ),
        IconButton(
          tooltip: viewMode == PublicationViewMode.cards
              ? AppLocalizations.of(context).showList
              : AppLocalizations.of(context).showCards,
          onPressed: () => onViewModeChanged(
            viewMode == PublicationViewMode.cards
                ? PublicationViewMode.list
                : PublicationViewMode.cards,
          ),
          icon: Icon(
            viewMode == PublicationViewMode.cards
                ? Icons.view_list_outlined
                : Icons.grid_view_outlined,
          ),
        ),
        if (!compactGrouping && onBookGroupingChanged != null)
          IconButton(
            key: const Key('library-book-grouping'),
            tooltip: groupBooksBySeries
                ? AppLocalizations.of(context).showIndividualBooks
                : AppLocalizations.of(context).groupBooksBySeries,
            onPressed: () => onBookGroupingChanged!(!groupBooksBySeries),
            icon: Icon(
              groupBooksBySeries
                  ? Icons.menu_book_outlined
                  : Icons.library_books_outlined,
            ),
          ),
        IconButton(
          tooltip: selectionMode
              ? AppLocalizations.of(context).doneSelecting
              : AppLocalizations.of(context).selectBooks,
          onPressed: () => onSelectionModeChanged(!selectionMode),
          icon: Icon(selectionMode ? Icons.close : Icons.checklist),
        ),
      ],
    );
  }
}
