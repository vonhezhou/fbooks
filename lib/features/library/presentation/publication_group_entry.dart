import 'package:fbooks/application/library/library_display_entries.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class PublicationGroupEntry extends StatelessWidget {
  const PublicationGroupEntry({
    super.key,
    required this.entry,
    required this.card,
    required this.selectionMode,
    required this.selectedIds,
    required this.onOpen,
    required this.onSelect,
    required this.onStartSelection,
  });
  final LibraryDisplayEntry entry;
  final bool card;
  final bool selectionMode;
  final Set<String> selectedIds;
  final VoidCallback onOpen;
  final VoidCallback onSelect;
  final VoidCallback onStartSelection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = entry.books
        .where((book) => selectedIds.contains(book.id))
        .length;
    final checked = selected == 0
        ? false
        : selected == entry.books.length
        ? true
        : null;
    final count =
        '${entry.isAudio ? l10n.audioTitle : l10n.ordinaryBooksLabel} · ${l10n.seriesBooksCount(entry.books.length)}';
    List<PopupMenuEntry<String>> menu() => [
      PopupMenuItem(value: 'open', child: Text(l10n.openSeries)),
      PopupMenuItem(value: 'select', child: Text(l10n.selectSeriesBooks)),
    ];
    void act(String value) {
      if (value == 'open') {
        onOpen();
      } else {
        onStartSelection();
      }
    }

    final actions = PopupMenuButton<String>(
      tooltip: l10n.seriesActions,
      onSelected: act,
      itemBuilder: (_) => menu(),
      icon: const Icon(Icons.more_vert, size: 18),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 180),
    );
    final colors = Theme.of(context).colorScheme;
    final cover = PublicationCover(
      publication: entry.books.first,
      borderRadius: BorderRadius.circular(5),
    );
    final body = card
        ? Material(
            color: selected > 0 ? colors.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
            child: InkWell(
              onTap: selectionMode ? onSelect : onOpen,
              borderRadius: BorderRadius.circular(5),
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AspectRatio(
                        aspectRatio: 3 / 4,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            cover,
                            Positioned(
                              left: 8,
                              bottom: 8,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.surface.withValues(alpha: .94),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        entry.isAudio
                                            ? Icons.library_music_outlined
                                            : Icons.library_books_outlined,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        l10n.bookSeries,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 72,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                entry.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.43,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Expanded(
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        count,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(fontSize: 12),
                                      ),
                                    ),
                                    SizedBox.square(
                                      dimension: 32,
                                      child: actions,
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
                  if (selectionMode)
                    Positioned(
                      left: 4,
                      top: 4,
                      child: IgnorePointer(
                        child: Checkbox(
                          tristate: true,
                          value: checked,
                          onChanged: null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          )
        : ListTile(
            contentPadding: EdgeInsets.zero,
            leading: selectionMode
                ? Checkbox(
                    tristate: true,
                    value: checked,
                    onChanged: (_) => onSelect(),
                  )
                : SizedBox(width: 36, height: 52, child: cover),
            title: Text(entry.title),
            subtitle: Text(count),
            trailing: actions,
            onTap: selectionMode ? onSelect : onOpen,
          );
    return GestureDetector(
      key: ValueKey('library-group-${entry.key}'),
      onLongPress: onStartSelection,
      onSecondaryTapUp: (details) async {
        final size = MediaQuery.sizeOf(context);
        final value = await showMenu<String>(
          context: context,
          position: RelativeRect.fromLTRB(
            details.globalPosition.dx,
            details.globalPosition.dy,
            size.width - details.globalPosition.dx,
            size.height - details.globalPosition.dy,
          ),
          items: menu(),
        );
        if (value != null) act(value);
      },
      child: body,
    );
  }
}
