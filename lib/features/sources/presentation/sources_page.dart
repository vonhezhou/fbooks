import 'package:fbooks/features/remote_files/presentation/remote_file_source_page.dart';
import 'package:fbooks/features/plugins/presentation/plugin_source_editor.dart';
import 'package:fbooks/features/plugins/presentation/plugin_source_page.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/features/kavita/presentation/kavita_source_editor.dart';
import 'package:fbooks/features/kavita/presentation/kavita_source_page.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_administration_page.dart';
import 'package:fbooks/app/window/window_caption.dart';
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
  const SourcesPage({super.key});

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
                LibrarySourceKind.plugin,
                Icons.extension_outlined,
                l10n.pluginSource,
              ),
              (LibrarySourceKind.webdav, Icons.cloud_outlined, 'WebDAV'),
              if (smbSupported)
                (
                  LibrarySourceKind.smb,
                  Icons.folder_shared_outlined,
                  l10n.smbShare,
                ),
              (LibrarySourceKind.opds, Icons.cloud_outlined, 'OPDS'),
              (LibrarySourceKind.kavita, Icons.menu_book_outlined, 'Kavita'),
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
    if (!context.mounted || kind == null) return;
    switch (kind) {
      case LibrarySourceKind.smb:
      case LibrarySourceKind.webdav:
        await showFileSourceEditor(context, kind: kind);
      case LibrarySourceKind.plugin:
        await showPluginSourceEditor(context);
      case LibrarySourceKind.local:
        break;
      case LibrarySourceKind.opds:
        await showOpdsSourceEditor(context);
      case LibrarySourceKind.audiobookshelf:
        await showAudiobookshelfSourceEditor(context);
      case LibrarySourceKind.kavita:
        await showKavitaSourceEditor(context);
      case LibrarySourceKind.mansou:
        await showMansouSourceEditor(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sources = ref.watch(librarySourcesProvider);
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
                  onPressed: () => _add(context),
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
                  for (final source in items.where(
                    (item) =>
                        item.kind != LibrarySourceKind.local &&
                        '${item.name} ${item.kind.name}'.toLowerCase().contains(
                          _query,
                        ),
                  ))
                    _SourceTile(key: ValueKey(source.id), source: source),
                  if (_query.isNotEmpty &&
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

Future<void> showSourceManagement(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: fbooksAppBar(
            title: Text(AppLocalizations.of(context).sourceManage),
          ),
          body: const SourcesPage(),
        ),
      ),
    );

Future<void> openSource(
  BuildContext context,
  LibrarySource source, {
  bool embedded = false,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (context) => source.kind.isFileSource
        ? RemoteFileSourcePage(source: source, embedded: embedded)
        : source.kind == LibrarySourceKind.plugin
        ? PluginSourcePage(source: source, embedded: embedded)
        : source.kind == LibrarySourceKind.opds
        ? OpdsCatalogPage(source: source, embedded: embedded)
        : source.kind == LibrarySourceKind.kavita
        ? KavitaSourcePage(source: source, embedded: embedded)
        : source.kind == LibrarySourceKind.audiobookshelf
        ? AudiobookshelfSourcePage(source: source, embedded: embedded)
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
    if (action == 'manage' || action == 'downloads') {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => action == 'manage'
              ? MansouSourceAdministrationPage(source: source)
              : MansouDownloadsPage(source: source),
        ),
      );
      return;
    }
    if (action == 'edit') {
      if (source.kind.isFileSource) {
        await showFileSourceEditor(context, kind: source.kind, source: source);
      } else if (source.kind == LibrarySourceKind.plugin) {
        await showPluginSourceEditor(context, source: source);
      } else if (source.kind == LibrarySourceKind.kavita) {
        await showKavitaSourceEditor(context, source: source);
      } else if (source.kind == LibrarySourceKind.opds) {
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
        if (source.kind.isFileSource) {
          await ref
              .read(remoteFileSourcesProvider(source.kind))
              .browse(source, const [], MansouImportCancellation());
        } else if (source.kind == LibrarySourceKind.plugin) {
          await ref
              .read(sourceCatalogProvider)
              .search(
                CatalogSearchRequest(source: source, keyword: ''),
                MansouImportCancellation(),
              )
              .single;
        } else if (source.kind == LibrarySourceKind.kavita) {
          await ref
              .read(kavitaClientProvider)
              .libraries(source, MansouImportCancellation());
        } else if (source.kind == LibrarySourceKind.opds) {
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
          if (source.kind.isFileSource) {
            await ref
                .read(remoteFileSourcesProvider(source.kind))
                .remove(source);
          } else if (source.kind == LibrarySourceKind.plugin) {
            await ref.read(pluginSourceManagerProvider).remove(source);
          } else if (source.kind == LibrarySourceKind.kavita) {
            await ref.read(kavitaSourceManagerProvider).remove(source);
          } else if (source.kind == LibrarySourceKind.audiobookshelf) {
            await ref.read(audiobookshelfSourceManagerProvider).remove(source);
          } else {
            await ref.read(mansouSourceManagerProvider).remove(source);
          }
          ref.invalidate(librarySourcesProvider);
        }
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = action == 'test'
              ? source.kind.isFileSource
                    ? fileSourceError(l10n, error, source.kind)
                    : l10n.sourceSearchFailed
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
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: Icon(
              source.kind == LibrarySourceKind.opds
                  ? Icons.cloud_outlined
                  : source.kind == LibrarySourceKind.audiobookshelf
                  ? Icons.headphones
                  : Icons.dns_outlined,
            ),
            title: Text(source.name),
            subtitle: Text(
              '${source.kind == LibrarySourceKind.opds
                  ? 'OPDS'
                  : source.kind == LibrarySourceKind.audiobookshelf
                  ? 'Audiobookshelf'
                  : source.kind == LibrarySourceKind.kavita
                  ? 'Kavita'
                  : source.kind == LibrarySourceKind.plugin
                  ? l10n.pluginSource
                  : source.kind.isFileSource
                  ? (source.kind == LibrarySourceKind.webdav ? 'WebDAV' : l10n.smbShare)
                  : 'Mansou'} · ${source.endpoint?.host ?? ''}',
            ),
            onTap: _busy ? null : () => _action('edit'),
            trailing: PopupMenuButton<String>(
              enabled: !_busy,
              tooltip: l10n.sourceManage,
              onSelected: _action,
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(l10n.editCatalog)),
                if (source.kind == LibrarySourceKind.mansou) ...[
                  PopupMenuItem(
                    value: 'manage',
                    child: Text(l10n.mansouManageSources),
                  ),
                  PopupMenuItem(
                    value: 'downloads',
                    child: Text(l10n.sourceDownloads),
                  ),
                ],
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
