import 'package:fbooks/app/providers.dart';
import 'package:fbooks/features/mansou/presentation/mansou_sources_section.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/opds/presentation/opds_catalog_page.dart';
import 'package:fbooks/features/opds/presentation/opds_source_actions.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 管理可用于导入和阅读的书源。
class PluginsPage extends ConsumerStatefulWidget {
  const PluginsPage({
    super.key,
    this.onImport,
    this.onShowLocalLibrary,
    this.isImporting = false,
  });

  final VoidCallback? onImport;
  final VoidCallback? onShowLocalLibrary;
  final bool isImporting;

  @override
  ConsumerState<PluginsPage> createState() => _PluginsPageState();
}

class _PluginsPageState extends ConsumerState<PluginsPage> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final sourceCount = ref
        .watch(libraryPublicationsProvider)
        .asData
        ?.value
        .where(
          (publication) => publication.source.kind == LibrarySourceKind.local,
        )
        .length;
    final l10n = AppLocalizations.of(context);
    final sources = ref.watch(librarySourcesProvider);
    bool matches(String text) =>
        text.toLowerCase().contains(_query.trim().toLowerCase());
    final opdsMatches = matches(
      '${l10n.opdsCatalogues} ${l10n.opdsCataloguesDescription}',
    );
    final matchingSources =
        sources.asData?.value
            .where((source) => source.kind == LibrarySourceKind.opds)
            .where(
              (source) =>
                  opdsMatches || matches('${source.name} ${source.endpoint}'),
            )
            .toList() ??
        [];
    final mansouMatches =
        matches('Mansou ${l10n.mansouDescription}') ||
        (sources.asData?.value.any(
              (source) =>
                  source.kind == LibrarySourceKind.mansou &&
                  matches('${source.name} ${source.endpoint}'),
            ) ??
            false);
    final visible = <Widget>[
      if (matches(
        '${l10n.localFilesPluginTitle} ${l10n.localFilesDescription}',
      ))
        _CapabilityCard(
          icon: Icons.folder_open_outlined,
          title: l10n.localFilesPluginTitle,
          description: l10n.localFilesDescription,
          status: l10n.enabled,
          detail: sourceCount == null
              ? null
              : l10n.localLibraryBookCount(sourceCount),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: widget.isImporting ? null : widget.onImport,
                icon: widget.isImporting
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add),
                label: Text(l10n.addBooks),
              ),
              TextButton(
                onPressed: widget.onShowLocalLibrary,
                child: Text(l10n.viewLocalLibrary),
              ),
            ],
          ),
        ),
      if (opdsMatches || matchingSources.isNotEmpty)
        _CapabilityCard(
          icon: Icons.cloud_outlined,
          title: l10n.opdsCatalogues,
          description: l10n.opdsCataloguesDescription,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: () => showOpdsSourceEditor(context),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.connectOpdsCatalog),
                ),
              ),
              const SizedBox(height: 12),
              sources.when(
                data: (_) => matchingSources.isEmpty
                    ? Text(l10n.noOpdsCatalogs)
                    : Column(
                        children: [
                          for (final source in matchingSources)
                            _OpdsSourceTile(
                              key: ValueKey(source.id),
                              source: source,
                            ),
                        ],
                      ),
                error: (error, stackTrace) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.catalogListLoadFailed),
                    TextButton(
                      onPressed: () => ref.invalidate(librarySourcesProvider),
                      child: Text(l10n.opdsRetryCatalog),
                    ),
                  ],
                ),
                loading: () => const LinearProgressIndicator(),
              ),
            ],
          ),
        ),
      if (mansouMatches)
        _CapabilityCard(
          icon: Icons.dns_outlined,
          title: 'Mansou',
          description: l10n.mansouDescription,
          child: MansouSourcesSection(query: _query),
        ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final mobile = MediaQuery.sizeOf(context).width < 1200;
        final horizontal = pageHorizontalPadding(context);
        return Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontal,
                vertical: 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!mobile) ...[
                    Text(
                      l10n.plugins,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.pluginsDescription,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    decoration: InputDecoration(
                      hintText: l10n.searchPlugins,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: visible.isEmpty
                  ? Center(
                      child: Text(
                        l10n.noPluginsFound,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontal,
                        vertical: 24,
                      ),
                      itemCount: visible.length,
                      itemBuilder: (context, index) => visible[index],
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _CapabilityCard extends StatelessWidget {
  const _CapabilityCard({
    required this.icon,
    required this.title,
    required this.description,
    this.status,
    this.detail,
    this.child,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? status;
  final String? detail;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 22, color: colors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 16,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (status != null) const SizedBox(width: 12),
                      if (status != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check_circle_outline,
                                size: 14,
                                color: colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                status!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  if (detail != null) const SizedBox(height: 8),
                  if (detail != null)
                    Text(
                      detail!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  if (child != null) ...[const SizedBox(height: 12), child!],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OpdsSourceTile extends ConsumerStatefulWidget {
  const _OpdsSourceTile({super.key, required this.source});

  final LibrarySource source;

  @override
  ConsumerState<_OpdsSourceTile> createState() => _OpdsSourceTileState();
}

class _OpdsSourceTileState extends ConsumerState<_OpdsSourceTile> {
  bool _testing = false;
  bool _removing = false;
  String? _testResult;

  @override
  void didUpdateWidget(covariant _OpdsSourceTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.source, widget.source)) _testResult = null;
  }

  Future<void> _testConnection() async {
    if (_testing || _removing) return;
    setState(() {
      _testing = true;
      _testResult = null;
    });
    final l10n = AppLocalizations.of(context);
    try {
      final credentials = await ref
          .read(opdsCredentialsRepositoryProvider)
          .load(widget.source.id);
      await ref
          .read(opdsCatalogClientProvider)
          .fetch(widget.source.endpoint!, credentials: credentials)
          .timeout(const Duration(seconds: 20));
      if (mounted) {
        setState(() => _testResult = l10n.catalogConnectionSucceeded);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _testResult = l10n.unableToLoadOpdsCatalog(error.toString()),
        );
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _remove() async {
    if (_testing || _removing) return;
    setState(() => _removing = true);
    await showOpdsSourceRemoval(context, ref, widget.source);
    if (mounted) setState(() => _removing = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.source.name,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text(
            widget.source.endpoint.toString(),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_testing) const LinearProgressIndicator(),
          if (_testResult != null) Text(_testResult!),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: _testing || _removing
                    ? null
                    : () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (context) =>
                                OpdsCatalogPage(source: widget.source),
                          ),
                        );
                        if (mounted) ref.invalidate(librarySourcesProvider);
                      },
                child: Text(l10n.browse),
              ),
              TextButton(
                onPressed: _testing || _removing ? null : _testConnection,
                child: Text(l10n.testCatalogConnection),
              ),
              TextButton(
                onPressed: _testing || _removing
                    ? null
                    : () =>
                          showOpdsSourceEditor(context, source: widget.source),
                child: Text(l10n.editCatalog),
              ),
              TextButton(
                onPressed: _testing || _removing ? null : _remove,
                child: Text(l10n.removeCatalog),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
