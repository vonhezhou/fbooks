import 'package:fbooks/features/library/presentation/url_import_dialog.dart';
import 'package:fbooks/features/library/presentation/wifi_transfer_dialog.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/features/library/presentation/publication_drop_target.dart';
import 'package:fbooks/features/library/presentation/publication_browser_controls.dart';
import 'package:fbooks/features/library/presentation/publication_list.dart';
import 'package:fbooks/features/collections/presentation/collection_label.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/features/opds/presentation/opds_source_actions.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/features/collections/presentation/collections_page.dart';
import 'package:fbooks/features/collections/presentation/collection_membership_manager.dart';
import 'package:fbooks/features/opds/presentation/opds_catalog_page.dart';
import 'package:fbooks/features/sources/presentation/sources_page.dart';
import 'package:fbooks/features/search/presentation/search_page.dart';
import 'package:fbooks/features/settings/presentation/settings_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:fbooks/gen/assets.gen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

enum _AppSection { library, search, collections, sources, settings }

class LibraryLandingPage extends ConsumerStatefulWidget {
  const LibraryLandingPage({super.key});

  @override
  ConsumerState<LibraryLandingPage> createState() => _LibraryLandingPageState();
}

class _LibraryLandingPageState extends ConsumerState<LibraryLandingPage> {
  bool _isImporting = false;
  var _section = _AppSection.library;
  final _visited = <_AppSection>{_AppSection.library};
  var _query = '';
  var _sourceFilter = PublicationSourceFilter.all;
  String? _sourceId;
  final _sectionStackKey = GlobalKey();
  var _formatFilter = PublicationFormatFilter.all;
  var _sort = PublicationSort.title;
  var _sortDescending = false;
  var _viewMode = PublicationViewMode.cards;
  var _selectionMode = false;
  final _selectedPublicationIds = <PublicationId>{};
  BookCollection? _selectedCollection;
  var _collectionsExpanded = true;
  bool? _sidebarCollapsed;

  @override
  Widget build(BuildContext context) {
    ref.listen(libraryNavigationControllerProvider, (_, _) {
      setState(() {
        _section = _AppSection.library;
        _selectedCollection = null;
        _query = '';
        _sourceFilter = PublicationSourceFilter.all;
        _sourceId = null;
        _formatFilter = PublicationFormatFilter.all;
        _selectionMode = false;
        _selectedPublicationIds.clear();
      });
    });
    final colorScheme = Theme.of(context).colorScheme;
    final publications = ref.watch(libraryPublicationsProvider);
    final libraryBody = publications.when(
      data: (items) {
        return _LibraryContent(
          isLibraryEmpty: items.isEmpty,
          publications: _filterPublications(items),
          query: _query,
          sourceFilter: _sourceFilter,
          sourceId: _sourceId,
          availableSources: {
            for (final item in items) item.source.id: item.source,
          }.values.toList(),
          onSourceIdChanged: (value) => setState(() {
            _sourceId = value;
            _sourceFilter = PublicationSourceFilter.all;
          }),
          formatFilter: _formatFilter,
          sort: _sort,
          onQueryChanged: (value) => setState(() => _query = value),
          onSourceFilterChanged: (value) => setState(() {
            _sourceFilter = value;
            _sourceId = null;
          }),
          onFormatFilterChanged: (value) =>
              setState(() => _formatFilter = value),
          onSortChanged: (value) => setState(() => _sort = value),
          sortDescending: _sortDescending,
          onSortDescendingChanged: (value) =>
              setState(() => _sortDescending = value),
          viewMode: _viewMode,
          onViewModeChanged: (value) => setState(() => _viewMode = value),
          selectionMode: _selectionMode,
          selectedPublicationIds: _selectedPublicationIds,
          onSelectionModeChanged: (enabled) => setState(() {
            _selectionMode = enabled;
            if (!enabled) {
              _selectedPublicationIds.clear();
            }
          }),
          onSelectionChanged: (id) => setState(() {
            if (!_selectedPublicationIds.add(id)) {
              _selectedPublicationIds.remove(id);
            }
          }),
          onSelectionStarted: (id) => setState(() {
            if (!_selectionMode) {
              _selectionMode = true;
              _selectedPublicationIds.clear();
            }
            _selectedPublicationIds.add(id);
          }),
          onSelectAll: () => setState(
            () => _selectedPublicationIds
              ..clear()
              ..addAll(_filterPublications(items).map((item) => item.id)),
          ),
          onManageCollections: () => showCollectionMembershipManager(
            context,
            ref,
            _selectedPublicationIds,
          ),
          onDeleteSelected: _deleteSelected,
        );
      },
      error: (error, stackTrace) => Center(
        child: Text(
          AppLocalizations.of(context).unableToLoadLibrary(error.toString()),
        ),
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
    );
    _visited.add(_section);
    Widget sectionBody(_AppSection section) => switch (section) {
      _AppSection.library =>
        MediaQuery.sizeOf(context).width >= 1200
            ? _DesktopLibraryPage(
                body: libraryBody,
                onConnectOpds: _connectOpdsCatalog,
                onBrowseOpds: _showOpdsCatalogs,
                onImport: _isImporting ? null : _importLocalPublications,
                onImportUrl: _isImporting ? null : _importUrl,
                onImportFolder: _isImporting ? null : _chooseFolderImport,
              )
            : libraryBody,
      _AppSection.search => const SearchPage(),
      _AppSection.collections =>
        _selectedCollection == null
            ? CollectionsPage(onCollectionSelected: _openCollection)
            : BookCollectionDetailContent(
                key: ValueKey(_selectedCollection!.id),
                collection: _selectedCollection!,
                showAppBar: false,
              ),
      _AppSection.sources => SourcesPage(
        isImporting: _isImporting,
        onImport: _importLocalPublications,
        onImportFolder: _chooseFolderImport,
        onImportUrl: _importUrl,
        onLocalLibrary: () => setState(() {
          _section = _AppSection.library;
          _sourceFilter = PublicationSourceFilter.local;
          _sourceId = null;
          _formatFilter = PublicationFormatFilter.all;
          _query = '';
        }),
      ),
      _AppSection.settings => const SettingsPage(),
    };
    final body = IndexedStack(
      key: _sectionStackKey,
      index: _section.index,
      children: [
        for (final section in _AppSection.values)
          _visited.contains(section)
              ? sectionBody(section)
              : const SizedBox.shrink(),
      ],
    );
    final collection = _section == _AppSection.collections
        ? _selectedCollection
        : null;
    final sidebarOwnsWindowControls =
        usesMacOSWindowControls && MediaQuery.sizeOf(context).width >= 600;
    final collectionAppBar = collection == null
        ? null
        : fbooksAppBar(
            showWindowControls: !sidebarOwnsWindowControls,
            leading: BackButton(onPressed: _showCollectionsOverview),
            title: Text(collectionLabel(context, collection)),
          );
    final layout = LayoutBuilder(
      builder: (context, constraints) {
        final sidebarCollapsed =
            _sidebarCollapsed ?? constraints.maxWidth < 1200;
        final sidebar = _DesktopSidebar(
          collapsed: sidebarCollapsed,
          onToggleCollapsed: () =>
              setState(() => _sidebarCollapsed = !sidebarCollapsed),
          section: _section,
          onSelected: (section) => setState(() {
            _section = section;
            _selectedCollection = null;
          }),
          collectionsExpanded: _collectionsExpanded,
          onCollectionsExpandedChanged: (expanded) =>
              setState(() => _collectionsExpanded = expanded),
          onCollectionsOverviewSelected: _showCollectionsOverview,
          selectedCollectionId: _section == _AppSection.collections
              ? _selectedCollection?.id
              : null,
          onCollectionSelected: _openCollection,
        );
        if (constraints.maxWidth < 1200) {
          final compactPage = Scaffold(
            appBar:
                collectionAppBar ??
                fbooksAppBar(
                  showWindowControls: !sidebarOwnsWindowControls,
                  title: Text(
                    _section == _AppSection.library
                        ? AppLocalizations.of(context).library
                        : _sectionLabel(context),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  actions: _section == _AppSection.library
                      ? _compactActions(context)
                      : [],
                ),
            body: body,
            floatingActionButton: _section == _AppSection.library
                ? _addBooksButton()
                : null,
            bottomNavigationBar: constraints.maxWidth >= 600
                ? null
                : NavigationBar(
                    selectedIndex: _section.index,
                    onDestinationSelected: (index) => setState(() {
                      _section = _AppSection.values[index];
                      _selectedCollection = null;
                    }),
                    destinations: [
                      NavigationDestination(
                        icon: Icon(Icons.library_books_outlined),
                        label: AppLocalizations.of(context).library,
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.search),
                        label: AppLocalizations.of(context).searchTitle,
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.format_list_bulleted_rounded),
                        label: AppLocalizations.of(context).collections,
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.source_outlined),
                        label: AppLocalizations.of(context).sourcesTitle,
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.settings_outlined),
                        label: AppLocalizations.of(context).settings,
                      ),
                    ],
                  ),
          );
          return constraints.maxWidth >= 600
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    sidebar,
                    Expanded(child: compactPage),
                  ],
                )
              : compactPage;
        }
        return Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sidebar,
              Expanded(
                child: Column(
                  children: [
                    if (collectionAppBar != null)
                      SizedBox(
                        height: collectionAppBar.preferredSize.height,
                        child: collectionAppBar,
                      )
                    else if (_section != _AppSection.library)
                      DesktopWindowCaption(
                        showControls: !sidebarOwnsWindowControls,
                      ),
                    Expanded(
                      child: Material(
                        key: const Key('primary-content-surface'),
                        color: colorScheme.surface,
                        child: body,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
    return PublicationDropTarget(
      enabled: !_isImporting,
      onDrop: (drops) => _runImport(
        () => ref.read(localPublicationDropImporterProvider).import(drops),
      ),
      child: layout,
    );
  }

  void _showCollectionsOverview() => setState(() {
    _section = _AppSection.collections;
    _selectedCollection = null;
  });

  void _openCollection(BookCollection collection) {
    if (MediaQuery.sizeOf(context).width < 600) {
      openBookCollection(context, collection);
      return;
    }
    setState(() {
      _section = _AppSection.collections;
      _selectedCollection = collection;
    });
  }

  Future<void> _deleteSelected() async {
    final selected = {..._selectedPublicationIds};
    if (selected.isEmpty) {
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => FbooksDialog(
        destructive: true,
        title: Text(AppLocalizations.of(context).removeSelectedTitle),
        content: Text(
          AppLocalizations.of(context).selectedBooksRemoval(selected.length),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppLocalizations.of(context).remove),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) {
      return;
    }
    final remover = ref.read(libraryPublicationRemoverProvider);
    for (final id in selected) {
      await remover.remove(id, deleteManagedFiles: false);
    }
    if (mounted) {
      setState(() {
        _selectedPublicationIds.clear();
        _selectionMode = false;
      });
    }
  }

  List<Publication> _filterPublications(List<Publication> publications) =>
      filterPublications(
        publications.where(
          (book) => _sourceId == null || book.source.id == _sourceId,
        ),
        query: _query,
        sourceFilter: _sourceFilter,
        formatFilter: _formatFilter,
        sort: _sort,
        sortDescending: _sortDescending,
      );

  Widget _addBooksButton() => FloatingActionButton(
    tooltip: AppLocalizations.of(context).addBooks,
    shape: const CircleBorder(),
    onPressed: _isImporting ? null : _importLocalPublications,
    child: _isImporting
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Theme.of(context).colorScheme.onPrimary,
            ),
          )
        : const Icon(Icons.add),
  );

  List<Widget> _compactActions(BuildContext context) => [
    const WifiTransferButton(),
    IconButton(
      tooltip: AppLocalizations.of(context).urlImportTitle,
      onPressed: _isImporting ? null : _importUrl,
      icon: const Icon(Icons.link_outlined),
    ),
    IconButton(
      tooltip: AppLocalizations.of(context).importFolder,
      onPressed: _isImporting ? null : _chooseFolderImport,
      icon: const Icon(Icons.drive_folder_upload_outlined),
    ),
    IconButton(
      tooltip: AppLocalizations.of(context).connectOpdsCatalog,
      onPressed: _connectOpdsCatalog,
      icon: const Icon(Icons.add_to_queue_outlined),
    ),
    IconButton(
      tooltip: AppLocalizations.of(context).browseOpdsCatalogs,
      onPressed: _showOpdsCatalogs,
      icon: const Icon(Icons.cloud_outlined),
    ),
  ];

  String _sectionLabel(BuildContext context) => switch (_section) {
    _AppSection.library => AppLocalizations.of(context).appTitle,
    _AppSection.search => AppLocalizations.of(context).searchTitle,
    _AppSection.collections => AppLocalizations.of(context).collections,
    _AppSection.sources => AppLocalizations.of(context).sourcesTitle,
    _AppSection.settings => AppLocalizations.of(context).settings,
  };

  Future<void> _chooseFolderImport() async {
    if (_isImporting) return;
    setState(() => _isImporting = true);
    final l10n = AppLocalizations.of(context);
    bool? images;
    try {
      images = await showDialog<bool>(
        context: context,
        builder: (context) => FbooksDialog(
          title: Text(l10n.importFolder),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(l10n.importDocumentFolder),
                onTap: () => Navigator.pop(context, false),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(l10n.importImageFolder),
                subtitle: Text(l10n.imageFolderDescription),
                onTap: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
    if (images == null || !mounted) return;
    await _importLocalPublications(
      documentFolder: !images,
      imageFolder: images,
    );
  }

  Future<void> _importLocalPublications({
    bool documentFolder = false,
    bool imageFolder = false,
  }) => _runImport(() async {
    final List<LocalPublicationCandidate> candidates;
    if (imageFolder) {
      final candidate = await ref.read(localImageFolderPickerProvider).pick();
      candidates = candidate == null ? [] : [candidate];
    } else if (documentFolder) {
      final candidate = await ref
          .read(localDocumentFolderPickerProvider)
          .pick();
      candidates = candidate == null ? [] : [candidate];
    } else {
      candidates = await ref.read(localPublicationPickerProvider).pick();
    }
    if (!mounted) {
      for (final candidate in candidates) {
        await candidate.access?.release();
      }
      return null;
    }
    if (candidates.isEmpty) return null;
    return ref
        .read(localPublicationImporterProvider)
        .importCandidates(candidates);
  });

  Future<void> _importUrl() => _runImport(() => showUrlImportDialog(context));

  Future<void> _runImport(
    Future<LocalPublicationImportResult?> Function() operation,
  ) async {
    if (_isImporting) return;
    setState(() => _isImporting = true);
    ScaffoldMessenger.of(context).clearSnackBars();
    try {
      final result = await ref
          .read(publicationImportCoordinatorProvider)
          .run(operation);
      if (!mounted || result == null) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).importSummary(
              result.imported.length,
              result.duplicates.length,
              result.unsupported.length,
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)
                .unableToAddPublications(error.toString()),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isImporting = false);
      }
    }
  }

  Future<void> _connectOpdsCatalog() async {
    final source = await showOpdsSourceEditor(context);
    if (source == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => OpdsCatalogPage(source: source),
      ),
    );
  }

  Future<void> _showOpdsCatalogs() async {
    final sources = await ref
        .read(librarySourceRepositoryProvider)
        .listSources();
    final opdsSources = sources
        .where((source) => source.kind == LibrarySourceKind.opds)
        .toList();
    if (!mounted) {
      return;
    }
    if (opdsSources.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).noOpdsCatalogs)),
      );
      return;
    }

    final selectedSource = await showDialog<LibrarySource>(
      context: context,
      builder: (context) => FbooksDialog(
        title: Text(AppLocalizations.of(context).opdsCatalogs),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final source in opdsSources)
              ListTile(
                leading: const Icon(Icons.cloud_outlined),
                title: Text(source.name),
                subtitle: Text(source.endpoint.toString()),
                onTap: () => Navigator.of(context).pop(source),
              ),
          ],
        ),
      ),
    );
    if (selectedSource == null || !mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => OpdsCatalogPage(source: selectedSource),
      ),
    );
  }
}

class _DesktopSidebar extends ConsumerWidget {
  const _DesktopSidebar({
    required this.collapsed,
    required this.onToggleCollapsed,
    required this.section,
    required this.onSelected,
    required this.collectionsExpanded,
    required this.onCollectionsExpandedChanged,
    required this.onCollectionsOverviewSelected,
    required this.selectedCollectionId,
    required this.onCollectionSelected,
  });

  final bool collapsed;
  final VoidCallback onToggleCollapsed;
  final _AppSection section;
  final ValueChanged<_AppSection> onSelected;
  final bool collectionsExpanded;
  final ValueChanged<bool> onCollectionsExpandedChanged;
  final VoidCallback onCollectionsOverviewSelected;
  final String? selectedCollectionId;
  final ValueChanged<BookCollection> onCollectionSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customCollections = collapsed
        ? const <BookCollection>[]
        : ref.watch(bookCollectionsProvider).asData?.value ??
              const <BookCollection>[];
    final collections = [...SystemBookCollections.all, ...customCollections];
    final colors = Theme.of(context).colorScheme;
    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeInOutCubic,
      alignment: Alignment.centerLeft,
      child: Container(
        key: const Key('desktop-sidebar'),
        width: collapsed ? 64 : 216,
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          border: Border(
            right: BorderSide(
              color: colors.outlineVariant.withValues(alpha: .25),
            ),
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (usesMacOSWindowControls)
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      DesktopWindowControls(compact: collapsed),
                      Expanded(child: DragToMoveArea(child: SizedBox.expand())),
                    ],
                  ),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  children: [
                    _SidebarItem(
                      iconOnly: collapsed,
                      icon: Icons.library_books_outlined,
                      label: AppLocalizations.of(context).library,
                      selected: section == _AppSection.library,
                      onTap: () => onSelected(_AppSection.library),
                    ),
                    _SidebarItem(
                      iconOnly: collapsed,
                      icon: Icons.search,
                      label: AppLocalizations.of(context).searchTitle,
                      selected: section == _AppSection.search,
                      onTap: () => onSelected(_AppSection.search),
                    ),
                    if (collapsed)
                      _SidebarItem(
                        key: const Key('collapsed-collections-entry'),
                        iconOnly: true,
                        icon: Icons.format_list_bulleted_rounded,
                        label: AppLocalizations.of(context).collections,
                        selected: section == _AppSection.collections,
                        onTap: onCollectionsOverviewSelected,
                      )
                    else
                      _CollectionsSidebarGroup(
                        collections: collections,
                        expanded: collectionsExpanded,
                        selected: section == _AppSection.collections,
                        onExpandedChanged: onCollectionsExpandedChanged,
                        onOverviewSelected: onCollectionsOverviewSelected,
                        selectedCollectionId: selectedCollectionId,
                        onCollectionSelected: onCollectionSelected,
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SidebarItem(
                      iconOnly: collapsed,
                      icon: Icons.source_outlined,
                      label: AppLocalizations.of(context).sourcesTitle,
                      selected: section == _AppSection.sources,
                      onTap: () => onSelected(_AppSection.sources),
                    ),
                    _SidebarItem(
                      iconOnly: collapsed,
                      icon: Icons.settings_outlined,
                      label: AppLocalizations.of(context).settings,
                      selected: section == _AppSection.settings,
                      onTap: () => onSelected(_AppSection.settings),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      expanded: !collapsed,
                      child: Tooltip(
                        message: collapsed
                            ? AppLocalizations.of(context).expandSidebar
                            : AppLocalizations.of(context).collapseSidebar,
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          child: InkWell(
                            key: const Key('sidebar-brand-toggle'),
                            borderRadius: BorderRadius.circular(8),
                            onTap: onToggleCollapsed,
                            child: SizedBox(
                              height: 44,
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: collapsed ? 0 : 10,
                                ),
                                child: Row(
                                  mainAxisAlignment: collapsed
                                      ? MainAxisAlignment.center
                                      : MainAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(5),
                                      child: Image(
                                        key: const Key('brand-logo'),
                                        image: Assets.launcherIcon.fbooksIcon
                                            .provider(),
                                        width: 24,
                                        height: 24,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                    if (!collapsed) ...[
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          AppLocalizations.of(context).appTitle,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall,
                                        ),
                                      ),
                                      Icon(
                                        Icons
                                            .keyboard_double_arrow_left_rounded,
                                        size: 16,
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CollectionsSidebarGroup extends StatelessWidget {
  const _CollectionsSidebarGroup({
    required this.collections,
    required this.expanded,
    required this.selected,
    required this.onExpandedChanged,
    required this.onOverviewSelected,
    required this.selectedCollectionId,
    required this.onCollectionSelected,
  });

  final List<BookCollection> collections;
  final bool expanded;
  final bool selected;
  final ValueChanged<bool> onExpandedChanged;
  final VoidCallback onOverviewSelected;
  final String? selectedCollectionId;
  final ValueChanged<BookCollection> onCollectionSelected;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _SidebarItem(
        icon: Icons.format_list_bulleted_rounded,
        label: AppLocalizations.of(context).collections,
        selected: selected,
        onTap: onOverviewSelected,
        trailing: IconButton(
          tooltip: expanded
              ? AppLocalizations.of(context).collapseCollections
              : AppLocalizations.of(context).expandCollections,
          onPressed: () => onExpandedChanged(!expanded),
          style: IconButton.styleFrom(
            minimumSize: const Size.square(28),
            fixedSize: const Size.square(28),
            padding: EdgeInsets.zero,
            foregroundColor: selected
                ? Theme.of(context).colorScheme.onSurface
                : Theme.of(context).colorScheme.onSurfaceVariant,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: Icon(
            expanded ? Icons.expand_less : Icons.expand_more,
            size: 20,
          ),
        ),
      ),
      if (expanded)
        for (final collection in collections)
          _CollectionSidebarItem(
            collection: collection,
            selected: selectedCollectionId == collection.id,
            onTap: () => onCollectionSelected(collection),
          ),
    ],
  );
}

class _CollectionSidebarItem extends ConsumerWidget {
  const _CollectionSidebarItem({
    required this.collection,
    required this.selected,
    required this.onTap,
  });

  final BookCollection collection;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref
        .watch(collectionPublicationIdsProvider(collection.id))
        .asData
        ?.value
        .length;
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: _SidebarItem(
        key: Key('sidebar-collection-${collection.id}'),
        icon: _collectionIcon(collection.id),
        label: collectionLabel(context, collection),
        selected: selected,
        compact: true,
        onTap: onTap,
        trailing: SizedBox(
          width: 28,
          child: count == null
              ? null
              : Text(
                  '$count',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected
                        ? Theme.of(context).colorScheme.onSurface
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
        ),
      ),
    );
  }
}

IconData _collectionIcon(String id) => switch (id) {
  SystemBookCollections.readLater => Icons.schedule_outlined,
  SystemBookCollections.favorites => Icons.favorite_border,
  SystemBookCollections.finished => Icons.check_circle_outline,
  _ => Icons.bookmark_outline,
};

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.compact = false,
    this.iconOnly = false,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool compact;
  final bool iconOnly;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = selected
        ? colors.onSurface
        : compact
        ? colors.onSurfaceVariant
        : colors.onSurface;
    final item = Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? colors.surfaceContainerHighest : Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          child: SizedBox(
            height: isDesktopTargetPlatform ? (compact ? 32 : 36) : 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: iconOnly
                  ? Center(
                      child: Icon(
                        icon,
                        size: 20,
                        color: selected
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                    )
                  : Row(
                      children: [
                        SizedBox(
                          width: compact ? 24 : 28,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Icon(
                              icon,
                              size: compact ? 16 : 19,
                              color: selected
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: foreground,
                              fontSize: compact ? 13 : 14,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        ?trailing,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      child: iconOnly ? Tooltip(message: label, child: item) : item,
    );
  }
}

class _DesktopHeader extends StatelessWidget {
  const _DesktopHeader({
    required this.onConnectOpds,
    required this.onBrowseOpds,
    required this.onImport,
    required this.onImportFolder,
    required this.onImportUrl,
  });

  final VoidCallback onConnectOpds;
  final VoidCallback onBrowseOpds;
  final VoidCallback? onImport;
  final VoidCallback? onImportFolder;
  final VoidCallback? onImportUrl;

  @override
  Widget build(BuildContext context) {
    final title = Align(
      alignment: Alignment.centerLeft,
      child: Text(
        AppLocalizations.of(context).yourLibrary,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
    );
    return SizedBox(
      height: 48,
      child: Row(
        key: const Key('desktop-library-header'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: isDesktopTargetPlatform
                ? DragToMoveArea(child: title)
                : title,
          ),
          const WifiTransferButton(),
          IconButton(
            tooltip: AppLocalizations.of(context).urlImportTitle,
            onPressed: onImportUrl,
            icon: const Icon(Icons.link_outlined),
          ),
          IconButton(
            tooltip: AppLocalizations.of(context).addBooks,
            onPressed: onImport,
            icon: const Icon(Icons.add),
          ),
          IconButton(
            tooltip: AppLocalizations.of(context).importFolder,
            onPressed: onImportFolder,
            icon: const Icon(Icons.drive_folder_upload_outlined),
          ),
          IconButton(
            tooltip: AppLocalizations.of(context).browseOpdsCatalogs,
            onPressed: onBrowseOpds,
            icon: const Icon(Icons.cloud_outlined),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            tooltip: AppLocalizations.of(context).connectOpdsCatalog,
            onPressed: onConnectOpds,
            icon: const Icon(Icons.add_to_queue_outlined),
            visualDensity: VisualDensity.compact,
          ),
          if (isDesktopTargetPlatform && !usesMacOSWindowControls)
            const DesktopWindowControls(),
        ],
      ),
    );
  }
}

class _DesktopLibraryPage extends StatelessWidget {
  const _DesktopLibraryPage({
    required this.body,
    required this.onConnectOpds,
    required this.onBrowseOpds,
    required this.onImport,
    required this.onImportFolder,
    required this.onImportUrl,
  });

  final Widget body;
  final VoidCallback onConnectOpds;
  final VoidCallback onBrowseOpds;
  final VoidCallback? onImport;
  final VoidCallback? onImportFolder;
  final VoidCallback? onImportUrl;

  @override
  Widget build(BuildContext context) => _DesktopLibraryLayout(
    child: Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            pageHorizontalPadding(context),
            isDesktopTargetPlatform ? 0 : 16,
            isDesktopTargetPlatform ? 0 : pageHorizontalPadding(context),
            16,
          ),
          child: _DesktopHeader(
            onConnectOpds: onConnectOpds,
            onBrowseOpds: onBrowseOpds,
            onImport: onImport,
            onImportFolder: onImportFolder,
            onImportUrl: onImportUrl,
          ),
        ),
        Expanded(child: body),
      ],
    ),
  );
}

class _DesktopLibraryLayout extends InheritedWidget {
  const _DesktopLibraryLayout({required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DesktopLibraryLayout>() !=
      null;

  @override
  bool updateShouldNotify(_DesktopLibraryLayout oldWidget) => false;
}

class _EmptyLibraryView extends StatelessWidget {
  const _EmptyLibraryView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_stories_outlined, size: 64),
            SizedBox(height: 16),
            Text(
              AppLocalizations.of(context).libraryWelcome,
              style: TextStyle(fontSize: 20),
            ),
            SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).libraryWelcomeDescription,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryContent extends StatelessWidget {
  const _LibraryContent({
    required this.isLibraryEmpty,
    required this.publications,
    required this.query,
    required this.sourceFilter,
    required this.sourceId,
    required this.availableSources,
    required this.onSourceIdChanged,
    required this.formatFilter,
    required this.sort,
    required this.onQueryChanged,
    required this.onSourceFilterChanged,
    required this.onFormatFilterChanged,
    required this.onSortChanged,
    required this.sortDescending,
    required this.onSortDescendingChanged,
    required this.viewMode,
    required this.onViewModeChanged,
    required this.selectionMode,
    required this.selectedPublicationIds,
    required this.onSelectionModeChanged,
    required this.onSelectionChanged,
    required this.onSelectionStarted,
    required this.onSelectAll,
    required this.onManageCollections,
    required this.onDeleteSelected,
  });

  final bool isLibraryEmpty;
  final List<Publication> publications;
  final String query;
  final PublicationSourceFilter sourceFilter;
  final String? sourceId;
  final List<LibrarySource> availableSources;
  final ValueChanged<String?> onSourceIdChanged;
  final PublicationFormatFilter formatFilter;
  final PublicationSort sort;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<PublicationSourceFilter> onSourceFilterChanged;
  final ValueChanged<PublicationFormatFilter> onFormatFilterChanged;
  final ValueChanged<PublicationSort> onSortChanged;
  final bool sortDescending;
  final ValueChanged<bool> onSortDescendingChanged;
  final PublicationViewMode viewMode;
  final ValueChanged<PublicationViewMode> onViewModeChanged;
  final bool selectionMode;
  final Set<PublicationId> selectedPublicationIds;
  final ValueChanged<bool> onSelectionModeChanged;
  final ValueChanged<PublicationId> onSelectionChanged;
  final ValueChanged<PublicationId> onSelectionStarted;
  final VoidCallback onSelectAll;
  final VoidCallback onManageCollections;
  final Future<void> Function() onDeleteSelected;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (selectionMode)
        _LibrarySelectionBar(
          selectedCount: selectedPublicationIds.length,
          onDone: () => onSelectionModeChanged(false),
          onSelectAll: onSelectAll,
          onManageCollections: onManageCollections,
          onDelete: onDeleteSelected,
        )
      else
        _LibraryFilterBar(
          query: query,
          sourceFilter: sourceFilter,
          sourceId: sourceId,
          availableSources: availableSources,
          onSourceIdChanged: onSourceIdChanged,
          formatFilter: formatFilter,
          sort: sort,
          onQueryChanged: onQueryChanged,
          onSourceFilterChanged: onSourceFilterChanged,
          onFormatFilterChanged: onFormatFilterChanged,
          onSortChanged: onSortChanged,
          sortDescending: sortDescending,
          onSortDescendingChanged: onSortDescendingChanged,
          viewMode: viewMode,
          onViewModeChanged: onViewModeChanged,
          onSelectionModeChanged: onSelectionModeChanged,
        ),
      Expanded(
        child: isLibraryEmpty
            ? const _EmptyLibraryView()
            : publications.isEmpty
            ? const _NoSearchResults()
            : CustomScrollView(
                slivers: [
                  PublicationSliver(
                    publications: publications,
                    viewMode: viewMode,
                    selectionMode: selectionMode,
                    selectedPublicationIds: selectedPublicationIds,
                    onSelectionChanged: onSelectionChanged,
                    onSelectionStarted: onSelectionStarted,
                  ),
                ],
              ),
      ),
    ],
  );
}

class _LibrarySearchField extends StatefulWidget {
  const _LibrarySearchField({required this.query, required this.onChanged});
  final String query;
  final ValueChanged<String> onChanged;

  @override
  State<_LibrarySearchField> createState() => _LibrarySearchFieldState();
}

class _LibrarySearchFieldState extends State<_LibrarySearchField> {
  late final _controller = TextEditingController(text: widget.query);

  @override
  void didUpdateWidget(_LibrarySearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.text != widget.query) {
      _controller.value = TextEditingValue(
        text: widget.query,
        selection: TextSelection.collapsed(offset: widget.query.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: _controller,
    onChanged: widget.onChanged,
    style: const TextStyle(fontSize: 16, height: 1.4375),
    decoration: InputDecoration(
      hintText: AppLocalizations.of(context).searchBooks,
      prefixIcon: const Icon(Icons.search),
      suffixIcon: widget.query.isEmpty
          ? null
          : IconButton(
              tooltip: AppLocalizations.of(context).clearSearch,
              onPressed: () => widget.onChanged(''),
              icon: const Icon(Icons.clear),
            ),
    ),
  );
}

class _LibraryFilterBar extends StatelessWidget {
  const _LibraryFilterBar({
    required this.query,
    required this.sourceFilter,
    required this.sourceId,
    required this.availableSources,
    required this.onSourceIdChanged,
    required this.formatFilter,
    required this.sort,
    required this.onQueryChanged,
    required this.onSourceFilterChanged,
    required this.onFormatFilterChanged,
    required this.onSortChanged,
    required this.sortDescending,
    required this.onSortDescendingChanged,
    required this.viewMode,
    required this.onViewModeChanged,
    required this.onSelectionModeChanged,
  });

  final String query;
  final PublicationSourceFilter sourceFilter;
  final String? sourceId;
  final List<LibrarySource> availableSources;
  final ValueChanged<String?> onSourceIdChanged;
  final PublicationFormatFilter formatFilter;
  final PublicationSort sort;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<PublicationSourceFilter> onSourceFilterChanged;
  final ValueChanged<PublicationFormatFilter> onFormatFilterChanged;
  final ValueChanged<PublicationSort> onSortChanged;
  final bool sortDescending;
  final ValueChanged<bool> onSortDescendingChanged;
  final PublicationViewMode viewMode;
  final ValueChanged<PublicationViewMode> onViewModeChanged;
  final ValueChanged<bool> onSelectionModeChanged;

  @override
  Widget build(BuildContext context) {
    final desktop = _DesktopLibraryLayout.of(context);
    final mobile = MediaQuery.sizeOf(context).width < 1200;
    final horizontal = pageHorizontalPadding(context);
    final l10n = AppLocalizations.of(context);
    const categories = [
      PublicationFormatFilter.all,
      PublicationFormatFilter.comic,
      PublicationFormatFilter.ebook,
      PublicationFormatFilter.audio,
    ];
    final categoryLabels = [
      l10n.allPublications,
      l10n.comicFormat,
      l10n.ebookFormat,
      l10n.audioTitle,
    ];
    final tabIndex = switch (formatFilter) {
      PublicationFormatFilter.all => 0,
      PublicationFormatFilter.comic => 1,
      PublicationFormatFilter.audio => 3,
      _ => 2,
    };
    return Column(
      children: [
        Padding(
          key: const Key('library-filter-bar'),
          padding: EdgeInsets.fromLTRB(
            horizontal,
            desktop ? 0 : 16,
            horizontal,
            16,
          ),
          child: LayoutBuilder(
            key: const Key('library-filter-controls'),
            builder: (context, constraints) {
              final search = _LibrarySearchField(
                query: query,
                onChanged: onQueryChanged,
              );
              final controls = PublicationBrowserControls(
                sourceFilter: sourceFilter,
                selectedSourceId: sourceId,
                availableSources: availableSources,
                onSourceIdChanged: onSourceIdChanged,
                formatFilter: formatFilter,
                sort: sort,
                sortDescending: sortDescending,
                viewMode: viewMode,
                onSourceFilterChanged: onSourceFilterChanged,
                onFormatFilterChanged: onFormatFilterChanged,
                onSortChanged: onSortChanged,
                onSortDescendingChanged: onSortDescendingChanged,
                onViewModeChanged: onViewModeChanged,
                onSelectionModeChanged: onSelectionModeChanged,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (constraints.maxWidth >= 600)
                    Row(
                      children: [
                        Expanded(child: search),
                        const SizedBox(width: 12),
                        controls,
                      ],
                    )
                  else
                    search,
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: constraints.maxWidth < 600
                            ? DropdownButtonHideUnderline(
                                child: DropdownButton<int>(
                                  key: const Key('library-category-dropdown'),
                                  value: tabIndex,
                                  isExpanded: true,
                                  style: Theme.of(context).textTheme.labelLarge,
                                  items: [
                                    for (var i = 0; i < categories.length; i++)
                                      DropdownMenuItem(
                                        value: i,
                                        child: Text(categoryLabels[i]),
                                      ),
                                  ],
                                  onChanged: (index) {
                                    if (index != null) {
                                      onFormatFilterChanged(categories[index]);
                                    }
                                  },
                                ),
                              )
                            : DefaultTabController(
                                key: ValueKey(tabIndex),
                                length: 4,
                                initialIndex: tabIndex,
                                child: TabBar(
                                  isScrollable: true,
                                  tabAlignment: TabAlignment.start,
                                  dividerColor: Colors.transparent,
                                  indicatorSize: TabBarIndicatorSize.tab,
                                  labelPadding: EdgeInsets.symmetric(
                                    horizontal: mobile ? 8 : 16,
                                  ),
                                  onTap: (index) =>
                                      onFormatFilterChanged(categories[index]),
                                  tabs: [
                                    Tab(
                                      height: 44,
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          minWidth: mobile ? 0 : 58,
                                        ),
                                        child: Text(l10n.allPublications),
                                      ),
                                    ),
                                    Tab(height: 44, text: l10n.comicFormat),
                                    Tab(height: 44, text: l10n.ebookFormat),
                                    Tab(height: 44, text: l10n.audioTitle),
                                  ],
                                ),
                              ),
                      ),
                      if (constraints.maxWidth < 600) controls,
                    ],
                  ),
                ],
              );
            },
          ),
        ),
        const Divider(),
      ],
    );
  }
}

class _NoSearchResults extends StatelessWidget {
  const _NoSearchResults();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_outlined, size: 48),
          SizedBox(height: 12),
          Text(AppLocalizations.of(context).noMatchingPublications),
          SizedBox(height: 6),
          Text(
            AppLocalizations.of(context).noMatchingPublicationsDescription,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

class _LibrarySelectionBar extends ConsumerWidget {
  const _LibrarySelectionBar({
    required this.selectedCount,
    required this.onDone,
    required this.onSelectAll,
    required this.onManageCollections,
    required this.onDelete,
  });
  final int selectedCount;
  final VoidCallback onDone;
  final VoidCallback onSelectAll;
  final VoidCallback onManageCollections;
  final Future<void> Function() onDelete;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: pageHorizontalPadding(context),
        vertical: 8,
      ),
      child: Row(
        children: [
          IconButton(onPressed: onDone, icon: const Icon(Icons.close)),
          Text(AppLocalizations.of(context).selectedCount(selectedCount)),
          const Spacer(),
          TextButton(
            onPressed: onSelectAll,
            child: Text(AppLocalizations.of(context).selectAll),
          ),
          IconButton(
            tooltip: AppLocalizations.of(context).manageCollections,
            onPressed: selectedCount == 0 ? null : onManageCollections,
            icon: const Icon(Icons.playlist_add),
          ),
          IconButton(
            onPressed: selectedCount == 0 ? null : onDelete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
