import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

Future<void> showReaderBookmarks(
  BuildContext context, {
  required PublicationId publicationId,
  required ReadingLocator? Function() currentLocator,
  required String Function() defaultName,
  required ValueChanged<ReadingLocator> onSelected,
}) => showReaderPanel(
  context,
  panel: ReaderPanel.contents,
  desktopKey: const Key('reader-bookmarks-desktop'),
  child: ReaderBookmarksPanel(
    publicationId: publicationId,
    currentLocator: currentLocator,
    defaultName: defaultName,
    onSelected: onSelected,
  ),
);

class ReaderBookmarksButton extends StatelessWidget {
  const ReaderBookmarksButton({
    super.key,
    required this.publicationId,
    required this.currentLocator,
    required this.defaultName,
    required this.onSelected,
    this.color,
  });

  final PublicationId publicationId;
  final ReadingLocator? Function() currentLocator;
  final String Function() defaultName;
  final ValueChanged<ReadingLocator> onSelected;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: AppLocalizations.of(context).bookmarks,
    color: color,
    icon: const Icon(Icons.bookmarks_outlined),
    onPressed: () => showReaderBookmarks(
      context,
      publicationId: publicationId,
      currentLocator: currentLocator,
      defaultName: defaultName,
      onSelected: onSelected,
    ),
  );
}

class ReaderBookmarksPanel extends ConsumerStatefulWidget {
  const ReaderBookmarksPanel({
    super.key,
    required this.publicationId,
    required this.currentLocator,
    required this.defaultName,
    required this.onSelected,
  });
  final PublicationId publicationId;
  final ReadingLocator? Function() currentLocator;
  final String Function() defaultName;
  final ValueChanged<ReadingLocator> onSelected;

  @override
  ConsumerState<ReaderBookmarksPanel> createState() =>
      _ReaderBookmarksPanelState();
}

class _ReaderBookmarksPanelState extends ConsumerState<ReaderBookmarksPanel> {
  bool _deleting = false;

  Future<void> _edit([ReadingBookmark? bookmark]) async {
    final locator = bookmark?.locator ?? widget.currentLocator();
    final l10n = AppLocalizations.of(context);
    if (locator == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.bookmarkPositionUnavailable)));
      return;
    }
    final repository = ref.read(readingBookmarkRepositoryProvider);
    final id = bookmark?.id ?? const Uuid().v4();
    final created = DateTime.now();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _BookmarkNameDialog(
        initialName: bookmark?.name ?? widget.defaultName(),
        save: (name) => bookmark == null
            ? repository.add(
                ReadingBookmark(
                  id: id,
                  publicationId: widget.publicationId,
                  name: name,
                  locator: locator,
                  createdAt: created,
                ),
              )
            : repository.rename(widget.publicationId, id, name),
      ),
    );
    if (saved == true && mounted) {
      ref.invalidate(readingBookmarksProvider(widget.publicationId));
    }
  }

  Future<void> _delete(ReadingBookmark bookmark) async {
    setState(() => _deleting = true);
    try {
      await ref
          .read(readingBookmarkRepositoryProvider)
          .delete(widget.publicationId, bookmark.id);
      if (mounted) {
        ref.invalidate(readingBookmarksProvider(widget.publicationId));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).bookmarkWriteFailed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookmarks = ref.watch(readingBookmarksProvider(widget.publicationId));
    final l10n = AppLocalizations.of(context);
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.bookmarks,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: l10n.addBookmark,
                  onPressed: _deleting ? null : () => _edit(),
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
                IconButton(
                  tooltip: l10n.close,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: bookmarks.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(
                    readingBookmarksProvider(widget.publicationId),
                  ),
                  child: Text(l10n.bookmarksLoadFailed),
                ),
              ),
              data: (items) => items.isEmpty
                  ? Center(child: Text(l10n.noBookmarks))
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final bookmark = items[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 24,
                          ),
                          key: ValueKey(bookmark.id),
                          title: Text(bookmark.name),
                          onTap: _deleting
                              ? null
                              : () {
                                  Navigator.of(context).pop();
                                  widget.onSelected(bookmark.locator);
                                },
                          trailing: PopupMenuButton<String>(
                            enabled: !_deleting,
                            tooltip: l10n.edit,
                            onSelected: (action) {
                              if (action == 'rename') {
                                _edit(bookmark);
                              } else {
                                _delete(bookmark);
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                value: 'rename',
                                child: Text(l10n.renameBookmark),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(l10n.delete),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookmarkNameDialog extends StatefulWidget {
  const _BookmarkNameDialog({required this.initialName, required this.save});
  final String initialName;
  final Future<void> Function(String) save;
  @override
  State<_BookmarkNameDialog> createState() => _BookmarkNameDialogState();
}

class _BookmarkNameDialogState extends State<_BookmarkNameDialog> {
  late final _name = TextEditingController(text: widget.initialName);
  bool _saving = false;
  bool _failed = false;
  bool _empty = false;

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    setState(() {
      _empty = name.isEmpty;
      _failed = false;
    });
    if (name.isEmpty) return;
    setState(() => _saving = true);
    try {
      await widget.save(name);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(l10n.bookmarkName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('bookmark-name'),
              controller: _name,
              autofocus: true,
              enabled: !_saving,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                hintText: l10n.bookmarkName,
                errorText: _empty ? l10n.bookmarkNameRequired : null,
              ),
            ),
            if (_failed) Text(l10n.bookmarkWriteFailed),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
        ],
      ),
    );
  }
}
