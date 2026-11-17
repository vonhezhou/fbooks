import 'package:fbooks/features/audiobookshelf/presentation/audiobookshelf_source_editor.dart';
import 'package:fbooks/features/audiobookshelf/presentation/audiobookshelf_source_page.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_downloads_page.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_editor.dart';
import 'package:fbooks/features/opds/presentation/opds_catalog_page.dart';
import 'package:fbooks/features/opds/presentation/opds_source_actions.dart';
import 'package:fbooks/features/search/presentation/search_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SourcesPage extends ConsumerStatefulWidget {
  const SourcesPage({
    super.key,
    required this.onImport,
    required this.onLocalLibrary,
    this.isImporting = false,
    this.onImportFolder,
    this.onImportUrl,
  });
  final VoidCallback onImport;
  final VoidCallback? onImportFolder;
  final VoidCallback? onImportUrl;
  final VoidCallback onLocalLibrary;
  final bool isImporting;

  @override
  ConsumerState<SourcesPage> createState() => _SourcesPageState();
}

class _SourcesPageState extends ConsumerState<SourcesPage> {
  String _query = '';

  Future<void> _add(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final kind = await showDialog<LibrarySourceKind>(
      context: context,
      builder: (context) => FbooksDialog(
        title: Text(l10n.addSource),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in [
              (
                LibrarySourceKind.local,
                Icons.folder_open_outlined,
                l10n.sourceLocal,
              ),
              (LibrarySourceKind.opds, Icons.cloud_outlined, 'OPDS'),
              (LibrarySourceKind.mansou, Icons.dns_outlined, 'Mansou'),
              (
                LibrarySourceKind.audiobookshelf,
                Icons.headphones,
                'Audiobookshelf',
              ),
            ])
              ListTile(
                leading: Icon(entry.$2),
                title: Text(entry.$3),
                onTap: () => Navigator.pop(context, entry.$1),
              ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (kind) {
      case LibrarySourceKind.local:
        widget.onImport();
      case LibrarySourceKind.opds:
        await showOpdsSourceEditor(context);
      case LibrarySourceKind.audiobookshelf:
        await showAudiobookshelfSourceEditor(context);
      case LibrarySourceKind.mansou:
        await showMansouSourceEditor(context);
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sources = ref.watch(librarySourcesProvider);
    final count =
        ref
            .watch(libraryPublicationsProvider)
            .asData
            ?.value
            .where((book) => book.source.kind == LibrarySourceKind.local)
            .length ??
        0;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: pageHorizontalPadding(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: MediaQuery.sizeOf(context).width < 1200
                      ? const SizedBox.shrink()
                      : Text(
                          l10n.sourcesTitle,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                ),
                FilledButton.icon(
                  onPressed: widget.isImporting ? null : () => _add(context),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addSource),
                ),
              ],
            ),
          ),
          TextField(
            decoration: InputDecoration(
              hintText: l10n.searchSources,
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: sources.when(
              data: (items) => ListView(
                children: [
                  if (_query.isEmpty ||
                      l10n.sourceLocal.toLowerCase().contains(_query))
                    Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        leading: const Icon(Icons.folder_open_outlined),
                        title: Text(l10n.sourceLocal),
                        subtitle: Text(l10n.localLibraryBookCount(count)),
                        onTap: widget.onLocalLibrary,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.onImportUrl != null)
                              IconButton(
                                onPressed: widget.isImporting
                                    ? null
                                    : widget.onImportUrl,
                                tooltip: l10n.urlImportTitle,
                                icon: const Icon(Icons.link_outlined),
                              ),
                            if (widget.onImportFolder != null)
                              IconButton(
                                onPressed: widget.isImporting
                                    ? null
                                    : widget.onImportFolder,
                                tooltip: l10n.importDocumentFolder,
                                icon: const Icon(
                                  Icons.drive_folder_upload_outlined,
                                ),
                              ),
                            IconButton(
                              onPressed: widget.isImporting
                                  ? null
                                  : widget.onImport,
                              tooltip: l10n.addBooks,
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                      ),
                    ),
                  for (final source in items.where(
                    (item) =>
                        item.kind != LibrarySourceKind.local &&
                        '${item.name} ${item.kind.name}'.toLowerCase().contains(
                          _query,
                        ),
                  ))
                    _SourceTile(key: ValueKey(source.id), source: source),
                  if (_query.isNotEmpty &&
                      !l10n.sourceLocal.toLowerCase().contains(_query) &&
                      items.every(
                        (item) => !'${item.name} ${item.kind.name}'
                            .toLowerCase()
                            .contains(_query),
                      ))
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(l10n.sourceNoResults),
                    ),
                  if (_query.isEmpty &&
                      items.every(
                        (item) => item.kind == LibrarySourceKind.local,
                      ))
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(l10n.sourceAddHelp),
                    ),
                ],
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(librarySourcesProvider),
                  child: Text(l10n.retry),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void openSource(BuildContext context, LibrarySource source) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => source.kind == LibrarySourceKind.opds
            ? OpdsCatalogPage(source: source)
            : source.kind == LibrarySourceKind.audiobookshelf
            ? AudiobookshelfSourcePage(source: source)
            : MansouSourcePage(source: source),
      ),
    );

class _SourceTile extends ConsumerStatefulWidget {
  const _SourceTile({super.key, required this.source});
  final LibrarySource source;
  @override
  ConsumerState<_SourceTile> createState() => _SourceTileState();
}

class _SourceTileState extends ConsumerState<_SourceTile> {
  bool _busy = false;
  String? _message;

  Future<void> _action(String action) async {
    if (_busy) return;
    final source = widget.source;
    final l10n = AppLocalizations.of(context);
    if (action == 'edit') {
      if (source.kind == LibrarySourceKind.opds) {
        await showOpdsSourceEditor(context, source: source);
      } else if (source.kind == LibrarySourceKind.audiobookshelf) {
        await showAudiobookshelfSourceEditor(context, source: source);
      } else {
        await showMansouSourceEditor(context, source: source);
      }
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (action == 'test') {
        if (source.kind == LibrarySourceKind.opds) {
          final credentials = await ref
              .read(opdsCredentialsRepositoryProvider)
              .load(source.id);
          await ref
              .read(opdsCatalogClientProvider)
              .fetch(source.endpoint!, credentials: credentials);
        } else if (source.kind == LibrarySourceKind.audiobookshelf) {
          await ref
              .read(audiobookshelfClientProvider)
              .libraries(source, MansouImportCancellation());
        } else {
          final token = await ref
              .read(mansouTokenRepositoryProvider)
              .load(source.id);
          await ref
              .read(mansouClientProvider)
              .listDownloads(source, token: token);
        }
        if (mounted) setState(() => _message = l10n.catalogConnectionSucceeded);
      } else if (source.kind == LibrarySourceKind.opds) {
        await showOpdsSourceRemoval(context, ref, source);
      } else {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => FbooksDialog(
            destructive: true,
            title: Text(l10n.mansouRemoveServer),
            content: Text(source.name),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.remove),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          if (source.kind == LibrarySourceKind.audiobookshelf) {
            await ref.read(audiobookshelfSourceManagerProvider).remove(source);
          } else {
            await ref.read(mansouSourceManagerProvider).remove(source);
          }
          ref.invalidate(librarySourcesProvider);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = action == 'test'
              ? l10n.sourceSearchFailed
              : l10n.sourceRemoveFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final source = widget.source;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: Icon(
              source.kind == LibrarySourceKind.opds
                  ? Icons.cloud_outlined
                  : Icons.dns_outlined,
            ),
            title: Text(source.name),
            subtitle: Text(
              '${source.kind == LibrarySourceKind.opds
                  ? 'OPDS'
                  : source.kind == LibrarySourceKind.audiobookshelf
                  ? 'Audiobookshelf'
                  : 'Mansou'} · ${source.endpoint?.host ?? ''}',
            ),
            onTap: _busy ? null : () => openSource(context, source),
            trailing: PopupMenuButton<String>(
              enabled: !_busy,
              tooltip: l10n.sourceManage,
              onSelected: _action,
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(l10n.editCatalog)),
                PopupMenuItem(
                  value: 'test',
                  child: Text(l10n.sourceConnectionTest),
                ),
                PopupMenuItem(value: 'remove', child: Text(l10n.remove)),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(_message!),
            ),
        ],
      ),
    );
  }
}

class MansouSourcePage extends StatelessWidget {
  const MansouSourcePage({super.key, required this.source});
  final LibrarySource source;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(source.name),
      actions: [
        IconButton(
          tooltip: AppLocalizations.of(context).sourceDownloads,
          icon: const Icon(Icons.download_outlined),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => MansouDownloadsPage(source: source),
            ),
          ),
        ),
      ],
    ),
    body: SearchPage(source: source),
  );
}
