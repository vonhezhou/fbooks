import 'package:fbooks/features/search/presentation/search_page.dart';
import 'package:fbooks/application/sources/opds_catalog_books.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/opds/opds_catalog_request.dart';
import 'package:fbooks/features/opds/presentation/opds_source_actions.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OpdsCatalogPage extends ConsumerWidget {
  const OpdsCatalogPage({
    super.key,
    required this.source,
    this.endpoint,
    this.embedded = false,
  });

  final LibrarySource source;
  final Uri? endpoint;
  final bool embedded;

  Uri get _endpoint => endpoint ?? source.endpoint!;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final catalog = ref.watch(
      opdsCatalogProvider(
        OpdsCatalogRequest(sourceId: source.id, endpoint: _endpoint),
      ),
    );
    return Scaffold(
      appBar: fbooksAppBar(
        showWindowControls: !embedded,
        title: Text(source.name),
        actions: [
          if (catalog.asData?.value.search != null)
            IconButton(
              tooltip: l10n.searchTitle,
              icon: const Icon(Icons.search),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    appBar: fbooksAppBar(
                      showWindowControls: !embedded,
                      title: Text(source.name),
                    ),
                    body: SearchPage(source: source),
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: l10n.opdsRetryCatalog,
            onPressed: () => ref.invalidate(
              opdsCatalogProvider(
                OpdsCatalogRequest(sourceId: source.id, endpoint: _endpoint),
              ),
            ),
            icon: const Icon(Icons.refresh),
          ),
          if (!embedded)
            PopupMenuButton<_CatalogAction>(
              tooltip: l10n.opdsCatalogActions,
              onSelected: (action) => switch (action) {
                _CatalogAction.edit => _editCatalog(context, ref, source),
                _CatalogAction.remove => _removeCatalog(context, ref, source),
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _CatalogAction.edit,
                  child: Text(l10n.editCatalog),
                ),
                PopupMenuItem(
                  value: _CatalogAction.remove,
                  child: Text(l10n.removeCatalog),
                ),
              ],
            ),
        ],
      ),
      body: catalog.when(
        data: (value) => ListView(
          key: PageStorageKey((source.id, _endpoint)),
          children: [
            if (value.navigation.isNotEmpty) ...[
              ListTile(title: Text(l10n.browse)),
              for (final link in value.navigation)
                ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(link.title),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => OpdsCatalogPage(
                          source: source,
                          endpoint: link.href,
                          embedded: embedded,
                        ),
                      ),
                    );
                  },
                ),
              const Divider(),
            ],
            ListTile(title: Text(value.title)),
            for (final publication in catalogBooks(source, value))
              CatalogBookTile(book: publication),
            if (value.next != null)
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => OpdsCatalogPage(
                      source: source,
                      endpoint: value.next,
                      embedded: embedded,
                    ),
                  ),
                ),
                child: Text(l10n.searchMore),
              ),
          ],
        ),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.unableToLoadOpdsCatalog(error.toString()),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

enum _CatalogAction { edit, remove }

Future<void> _editCatalog(
  BuildContext context,
  WidgetRef ref,
  LibrarySource source,
) async {
  final updated = await showOpdsSourceEditor(context, source: source);
  if (updated == null) return;
  if (!context.mounted) {
    return;
  }
  Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (context) => OpdsCatalogPage(source: updated),
    ),
  );
}

Future<void> _removeCatalog(
  BuildContext context,
  WidgetRef ref,
  LibrarySource source,
) async {
  final removed = await showOpdsSourceRemoval(context, ref, source);
  if (removed && context.mounted) Navigator.of(context).pop();
}
