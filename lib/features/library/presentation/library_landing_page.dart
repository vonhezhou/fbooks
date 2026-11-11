import 'package:fbooks/features/collections/presentation/collection_label.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/features/collections/presentation/collections_page.dart';
import 'package:fbooks/features/collections/presentation/collection_membership_manager.dart';
import 'package:fbooks/features/library/presentation/publication_details_page.dart';
import 'package:fbooks/features/library/presentation/publication_card_grid_delegate.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:fbooks/features/opds/presentation/opds_catalog_page.dart';
import 'package:fbooks/features/plugins/presentation/plugins_page.dart';
import 'package:fbooks/features/reader/presentation/comic_reader_page.dart';
import 'package:fbooks/features/reader/presentation/pdf_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/settings/presentation/settings_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:fbooks/gen/assets.gen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

enum _AppSection { library, collections, plugins, settings }

enum _LibrarySourceFilter {
  all,
  local,
  opds;

  String label(AppLocalizations l10n) => switch (this) {
    all => l10n.allSources,
    local => l10n.localSource,
    opds => l10n.opdsSource,
  };
}

enum _LibraryFormatFilter {
  all,
  comic,
  ebook,
  epub,
  pdf,
  text;

  String label(AppLocalizations l10n) => switch (this) {
    all => l10n.allFormats,
    comic => l10n.comicFormat,
    ebook => l10n.ebookFormat,
    epub => l10n.epubFormat,
    pdf => 'PDF',
    text => l10n.textFormat,
  };
}

enum _LibrarySort {
  title,
  author,
  lastRead,
  added;

  String label(AppLocalizations l10n) => switch (this) {
    title => l10n.sortTitle,
    author => l10n.sortAuthor,
    lastRead => l10n.lastOpened,
    added => l10n.sortAdded,
  };
}

enum _LibraryViewMode { cards, list }

const _libraryCoverAspectRatio = 3 / 4;
const _publicationCardFooterExtent = 95.0;

enum _PublicationAction {
  open,
  details,
  favorite,
  readLater,
  finished,
  collection,
  repair,
  delete,
}

class LibraryLandingPage extends ConsumerStatefulWidget {
  const LibraryLandingPage({super.key});

  @override
  ConsumerState<LibraryLandingPage> createState() => _LibraryLandingPageState();
}

class _LibraryLandingPageState extends ConsumerState<LibraryLandingPage> {
  bool _isImporting = false;
  var _section = _AppSection.library;
  var _query = '';
  var _sourceFilter = _LibrarySourceFilter.all;
  var _formatFilter = _LibraryFormatFilter.all;
  var _sort = _LibrarySort.title;
  var _sortDescending = false;
  var _viewMode = _LibraryViewMode.cards;
  var _selectionMode = false;
  final _selectedPublicationIds = <PublicationId>{};
  BookCollection? _selectedCollection;
  var _collectionsExpanded = true;
  bool? _sidebarCollapsed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final publications = ref.watch(libraryPublicationsProvider);
    final libraryBody = publications.when(
      data: (items) {
        return _LibraryContent(
          isLibraryEmpty: items.isEmpty,
          publications: _filterPublications(items),
          query: _query,
          sourceFilter: _sourceFilter,
          formatFilter: _formatFilter,
          sort: _sort,
          onQueryChanged: (value) => setState(() => _query = value),
          onSourceFilterChanged: (value) =>
              setState(() => _sourceFilter = value),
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
    final body = switch (_section) {
      _AppSection.library => libraryBody,
      _AppSection.collections =>
        _selectedCollection == null
            ? CollectionsPage(onCollectionSelected: _openCollection)
            : BookCollectionDetailContent(
                key: ValueKey(_selectedCollection!.id),
                collection: _selectedCollection!,
                showAppBar: false,
              ),
      _AppSection.plugins => const PluginsPage(),
      _AppSection.settings => const SettingsPage(),
    };
    final collection = _section == _AppSection.collections
        ? _selectedCollection
        : null;
    final collectionAppBar = collection == null
        ? null
        : fbooksAppBar(
            leading: BackButton(onPressed: _showCollectionsOverview),
            title: Text(collectionLabel(context, collection)),
          );
    final desktopBody = switch (_section) {
      _AppSection.library => _DesktopLibraryPage(
        body: libraryBody,
        onConnectOpds: _connectOpdsCatalog,
        onBrowseOpds: _showOpdsCatalogs,
        onImport: _isImporting ? null : _importLocalPublications,
      ),
      _ => body,
    };
    return LayoutBuilder(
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
                        icon: Icon(Icons.collections_bookmark_outlined),
                        label: AppLocalizations.of(context).collections,
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.extension_outlined),
                        label: AppLocalizations.of(context).plugins,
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
                      const DesktopWindowCaption(),
                    Expanded(
                      child: Material(
                        key: const Key('primary-content-surface'),
                        color: colorScheme.surface,
                        child: desktopBody,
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
      builder: (context) => AlertDialog(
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

  List<Publication> _filterPublications(List<Publication> publications) {
    final normalizedQuery = _query.trim().toLowerCase();
    final filtered = publications.where((publication) {
      final matchesQuery =
          normalizedQuery.isEmpty ||
          publication.title.toLowerCase().contains(normalizedQuery) ||
          publication.authors.any(
            (author) => author.toLowerCase().contains(normalizedQuery),
          );
      final matchesSource = switch (_sourceFilter) {
        _LibrarySourceFilter.all => true,
        _LibrarySourceFilter.local =>
          publication.source.kind == LibrarySourceKind.local,
        _LibrarySourceFilter.opds =>
          publication.source.kind == LibrarySourceKind.opds,
      };
      final matchesFormat = switch (_formatFilter) {
        _LibraryFormatFilter.all => true,
        _LibraryFormatFilter.comic =>
          publication.format == PublicationFormat.comicArchive ||
              publication.format == PublicationFormat.comicDirectory,
        _LibraryFormatFilter.ebook =>
          publication.format == PublicationFormat.epub ||
              publication.format == PublicationFormat.pdf ||
              publication.format == PublicationFormat.text,
        _LibraryFormatFilter.epub =>
          publication.format == PublicationFormat.epub,
        _LibraryFormatFilter.pdf => publication.format == PublicationFormat.pdf,
        _LibraryFormatFilter.text =>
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
      final result = switch (_sort) {
        _LibrarySort.title => compareText(left.title, right.title),
        _LibrarySort.author => compareText(
          left.authors.isEmpty ? '' : left.authors.first,
          right.authors.isEmpty ? '' : right.authors.first,
        ),
        _LibrarySort.lastRead => compareDate(left.lastReadAt, right.lastReadAt),
        _LibrarySort.added => compareDate(left.addedAt, right.addedAt),
      };
      final ordered = _sortDescending ? -result : result;
      return ordered != 0 ? ordered : compareText(left.title, right.title);
    });
    return filtered;
  }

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
    _AppSection.collections => AppLocalizations.of(context).collections,
    _AppSection.plugins => AppLocalizations.of(context).plugins,
    _AppSection.settings => AppLocalizations.of(context).settings,
  };

  Future<void> _importLocalPublications() async {
    setState(() => _isImporting = true);
    try {
      final candidates = await ref.read(localPublicationPickerProvider).pick();
      if (candidates.isEmpty || !mounted) {
        return;
      }

      final result = await ref
          .read(localPublicationImporterProvider)
          .importCandidates(candidates);
      if (!mounted) {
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
    final endpointController = TextEditingController();
    final usernameController = TextEditingController();
    final passwordController = TextEditingController();
    final connect = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).connectOpdsCatalog),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: endpointController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'https://example.com/opds',
                  labelText: AppLocalizations.of(context).catalogUrl,
                ),
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: usernameController,
                decoration: InputDecoration(
                  labelText: AppLocalizations.of(context).usernameOptional,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passwordController,
                decoration: InputDecoration(
                  labelText: AppLocalizations.of(context).passwordOptional,
                ),
                obscureText: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppLocalizations.of(context).connect),
          ),
        ],
      ),
    );
    final endpointText = endpointController.text;
    final username = usernameController.text.trim();
    final password = passwordController.text;
    endpointController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    if (connect != true || !mounted) {
      return;
    }

    final endpoint = Uri.tryParse(endpointText.trim());
    if (endpoint == null ||
        !endpoint.hasAuthority ||
        (endpoint.scheme != 'http' && endpoint.scheme != 'https')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).validHttpCatalogUrlRequired,
          ),
        ),
      );
      return;
    }

    if (username.isNotEmpty != password.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).usernameAndPasswordRequired,
          ),
        ),
      );
      return;
    }
    final source = LibrarySource(
      id: 'opds:$endpoint',
      kind: LibrarySourceKind.opds,
      name: endpoint.host,
      endpoint: endpoint,
    );
    await ref.read(librarySourceRepositoryProvider).save(source);
    if (username.isNotEmpty) {
      await ref
          .read(opdsCredentialsRepositoryProvider)
          .save(
            source.id,
            OpdsCredentials(username: username, password: password),
          );
    }
    if (!mounted) {
      return;
    }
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

    final selectedSource = await showModalBottomSheet<LibrarySource>(
      context: context,
      builder: (context) => ListView(
        children: [
          ListTile(title: Text(AppLocalizations.of(context).opdsCatalogs)),
          for (final source in opdsSources)
            ListTile(
              leading: const Icon(Icons.cloud_outlined),
              title: Text(source.name),
              subtitle: Text(source.endpoint.toString()),
              onTap: () => Navigator.of(context).pop(source),
            ),
        ],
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
                    if (collapsed)
                      _SidebarItem(
                        key: const Key('collapsed-collections-entry'),
                        iconOnly: true,
                        icon: Icons.collections_bookmark_outlined,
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
                      icon: Icons.extension_outlined,
                      label: AppLocalizations.of(context).plugins,
                      selected: section == _AppSection.plugins,
                      onTap: () => onSelected(_AppSection.plugins),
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
        icon: Icons.collections_bookmark_outlined,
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
  });

  final VoidCallback onConnectOpds;
  final VoidCallback onBrowseOpds;
  final VoidCallback? onImport;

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
          IconButton(
            tooltip: AppLocalizations.of(context).addBooks,
            onPressed: onImport,
            icon: const Icon(Icons.add),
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
          if (isDesktopTargetPlatform) const DesktopWindowControls(),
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
  });

  final Widget body;
  final VoidCallback onConnectOpds;
  final VoidCallback onBrowseOpds;
  final VoidCallback? onImport;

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
  final _LibrarySourceFilter sourceFilter;
  final _LibraryFormatFilter formatFilter;
  final _LibrarySort sort;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<_LibrarySourceFilter> onSourceFilterChanged;
  final ValueChanged<_LibraryFormatFilter> onFormatFilterChanged;
  final ValueChanged<_LibrarySort> onSortChanged;
  final bool sortDescending;
  final ValueChanged<bool> onSortDescendingChanged;
  final _LibraryViewMode viewMode;
  final ValueChanged<_LibraryViewMode> onViewModeChanged;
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
            : _PublicationList(
                publications: publications,
                viewMode: viewMode,
                selectionMode: selectionMode,
                selectedPublicationIds: selectedPublicationIds,
                onSelectionChanged: onSelectionChanged,
                onSelectionStarted: onSelectionStarted,
              ),
      ),
    ],
  );
}

class _LibraryFilterBar extends StatelessWidget {
  const _LibraryFilterBar({
    required this.query,
    required this.sourceFilter,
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
  final _LibrarySourceFilter sourceFilter;
  final _LibraryFormatFilter formatFilter;
  final _LibrarySort sort;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<_LibrarySourceFilter> onSourceFilterChanged;
  final ValueChanged<_LibraryFormatFilter> onFormatFilterChanged;
  final ValueChanged<_LibrarySort> onSortChanged;
  final bool sortDescending;
  final ValueChanged<bool> onSortDescendingChanged;
  final _LibraryViewMode viewMode;
  final ValueChanged<_LibraryViewMode> onViewModeChanged;
  final ValueChanged<bool> onSelectionModeChanged;

  @override
  Widget build(BuildContext context) {
    final desktop = _DesktopLibraryLayout.of(context);
    final mobile = MediaQuery.sizeOf(context).width < 1200;
    final horizontal = pageHorizontalPadding(context);
    final l10n = AppLocalizations.of(context);
    final tabIndex = switch (formatFilter) {
      _LibraryFormatFilter.all => 0,
      _LibraryFormatFilter.comic => 1,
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
              final search = TextFormField(
                initialValue: query,
                onChanged: onQueryChanged,
                style: const TextStyle(fontSize: 16, height: 1.4375),
                decoration: InputDecoration(
                  hintText: l10n.searchBooks,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: AppLocalizations.of(context).clearSearch,
                          onPressed: () => onQueryChanged(''),
                          icon: const Icon(Icons.clear),
                        ),
                ),
              );
              final controls = Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  MenuAnchor(
                    menuChildren: [
                      SubmenuButton(
                        menuChildren: [
                          for (final value in _LibrarySourceFilter.values)
                            RadioMenuButton(
                              value: value,
                              groupValue: sourceFilter,
                              onChanged: (value) =>
                                  onSourceFilterChanged(value!),
                              child: Text(
                                value.label(AppLocalizations.of(context)),
                              ),
                            ),
                        ],
                        child: Text(AppLocalizations.of(context).sourceLabel),
                      ),
                      SubmenuButton(
                        menuChildren: [
                          for (final value in _LibraryFormatFilter.values)
                            RadioMenuButton(
                              value: value,
                              groupValue: formatFilter,
                              onChanged: (value) =>
                                  onFormatFilterChanged(value!),
                              child: Text(
                                value.label(AppLocalizations.of(context)),
                              ),
                            ),
                        ],
                        child: Text(AppLocalizations.of(context).formatLabel),
                      ),
                      const Divider(),
                      SubmenuButton(
                        menuChildren: [
                          for (final value in _LibrarySort.values)
                            RadioMenuButton(
                              value: value,
                              groupValue: sort,
                              onChanged: (value) => onSortChanged(value!),
                              child: Text(
                                value.label(AppLocalizations.of(context)),
                              ),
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
                      onPressed: () => controller.isOpen
                          ? controller.close()
                          : controller.open(),
                      icon: const Icon(Icons.tune),
                    ),
                  ),
                  IconButton(
                    tooltip: viewMode == _LibraryViewMode.cards
                        ? AppLocalizations.of(context).showList
                        : AppLocalizations.of(context).showCards,
                    onPressed: () => onViewModeChanged(
                      viewMode == _LibraryViewMode.cards
                          ? _LibraryViewMode.list
                          : _LibraryViewMode.cards,
                    ),
                    icon: Icon(
                      viewMode == _LibraryViewMode.cards
                          ? Icons.view_list_outlined
                          : Icons.grid_view_outlined,
                    ),
                  ),
                  IconButton(
                    tooltip: AppLocalizations.of(context).selectBooks,
                    onPressed: () => onSelectionModeChanged(true),
                    icon: const Icon(Icons.checklist),
                  ),
                ],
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
                        child: DefaultTabController(
                          key: ValueKey(tabIndex),
                          length: 3,
                          initialIndex: tabIndex,
                          child: TabBar(
                            isScrollable: !mobile,
                            tabAlignment: mobile
                                ? TabAlignment.fill
                                : TabAlignment.start,
                            dividerColor: Colors.transparent,
                            indicatorSize: TabBarIndicatorSize.tab,
                            labelPadding: EdgeInsets.symmetric(
                              horizontal: mobile ? 8 : 16,
                            ),
                            onTap: (index) => onFormatFilterChanged(
                              [
                                _LibraryFormatFilter.all,
                                _LibraryFormatFilter.comic,
                                _LibraryFormatFilter.ebook,
                              ][index],
                            ),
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

class _PublicationList extends ConsumerWidget {
  const _PublicationList({
    required this.publications,
    required this.viewMode,
    required this.selectionMode,
    required this.selectedPublicationIds,
    required this.onSelectionChanged,
    required this.onSelectionStarted,
  });

  final List<Publication> publications;
  final _LibraryViewMode viewMode;
  final bool selectionMode;
  final Set<PublicationId> selectedPublicationIds;
  final ValueChanged<PublicationId> onSelectionChanged;
  final ValueChanged<PublicationId> onSelectionStarted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (viewMode == _LibraryViewMode.cards) {
          final windowWidth = MediaQuery.sizeOf(context).width;
          final mobile = windowWidth < 1200;
          final spacing = pageHorizontalPadding(context);
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: spacing),
            child: GridView.builder(
              key: const Key('library-publication-grid'),
              padding: const EdgeInsets.only(top: 24, bottom: 96),
              gridDelegate: PublicationCardGridDelegate(
                crossAxisCount:
                    ((constraints.maxWidth - spacing) / (150 + spacing))
                        .floor()
                        .clamp(2, 12),
                coverAspectRatio: _libraryCoverAspectRatio,
                footerExtent: mobile ? 90 : _publicationCardFooterExtent,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
              ),
              itemCount: publications.length,
              itemBuilder: (context, index) => _PublicationCard(
                publication: publications[index],
                progress: ref
                    .watch(readingProgressProvider(publications[index].id))
                    .asData
                    ?.value,
                onTap: () =>
                    _openPublication(context, ref, publications[index]),
                onDetails: () =>
                    _showPublicationDetails(context, publications[index]),
                formatLabel: _formatLabel(publications[index].format),
                selected: selectedPublicationIds.contains(
                  publications[index].id,
                ),
                selectionMode: selectionMode,
                onSelected: () => onSelectionChanged(publications[index].id),
                onLongPress: () => onSelectionStarted(publications[index].id),
                onSecondaryTapUp: (details) => _showPublicationActionMenu(
                  context: context,
                  ref: ref,
                  publication: publications[index],
                  onOpen: () =>
                      _openPublication(context, ref, publications[index]),
                  onDetails: () =>
                      _showPublicationDetails(context, publications[index]),
                  position: _menuPosition(context, details.globalPosition),
                ),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: EdgeInsets.symmetric(
            horizontal: pageHorizontalPadding(context),
            vertical: 8,
          ),
          itemCount: publications.length,
          itemBuilder: (context, index) {
            final publication = publications[index];
            final progress = ref.watch(readingProgressProvider(publication.id));
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: () => onSelectionStarted(publication.id),
              onSecondaryTapUp: (details) => _showPublicationActionMenu(
                context: context,
                ref: ref,
                publication: publication,
                onOpen: () => _openPublication(context, ref, publication),
                onDetails: () => _showPublicationDetails(context, publication),
                position: _menuPosition(context, details.globalPosition),
              ),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: selectionMode
                    ? Checkbox(
                        value: selectedPublicationIds.contains(publication.id),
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
                    Text(_formatLabel(publication.format)),
                    _PublicationActionsButton(
                      publication: publication,
                      onOpen: () => _openPublication(context, ref, publication),
                      onDetails: () =>
                          _showPublicationDetails(context, publication),
                    ),
                  ],
                ),
                onTap: selectionMode
                    ? () => onSelectionChanged(publication.id)
                    : () => _openPublication(context, ref, publication),
              ),
            );
          },
          separatorBuilder: (context, index) => const Divider(height: 1),
        );
      },
    );
  }

  void _openPublication(
    BuildContext context,
    WidgetRef ref,
    Publication publication,
  ) {
    switch (publication.format) {
      case PublicationFormat.comicArchive:
        _openReader(
          context,
          ref,
          publication.id,
          MaterialPageRoute<void>(
            builder: (context) => ComicReaderPage(
              publicationId: publication.id,
              title: publication.title,
            ),
          ),
        );
        return;
      case PublicationFormat.epub || PublicationFormat.text:
        _openReader(
          context,
          ref,
          publication.id,
          MaterialPageRoute<void>(
            builder: (context) => FlowReaderPage(
              publicationId: publication.id,
              title: publication.title,
            ),
          ),
        );
        return;
      case PublicationFormat.pdf:
        _openReader(
          context,
          ref,
          publication.id,
          MaterialPageRoute<void>(
            builder: (context) => PdfReaderPage(
              publicationId: publication.id,
              title: publication.title,
            ),
          ),
        );
        return;
      default:
        return;
    }
  }

  Future<void> _openReader(
    BuildContext context,
    WidgetRef ref,
    PublicationId publicationId,
    Route<void> route,
  ) async {
    await Navigator.of(context).push(route);
    ref.invalidate(readingProgressProvider(publicationId));
  }

  void _showPublicationDetails(BuildContext context, Publication publication) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PublicationDetailsPage(publication: publication),
      ),
    );
  }

  String _formatLabel(PublicationFormat format) {
    return switch (format) {
      PublicationFormat.comicArchive => 'CBZ',
      PublicationFormat.comicDirectory => 'Comic',
      PublicationFormat.epub => 'EPUB',
      PublicationFormat.pdf => 'PDF',
      PublicationFormat.text => 'TXT',
    };
  }
}

class _PublicationCard extends StatelessWidget {
  const _PublicationCard({
    required this.publication,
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
    final mobile = MediaQuery.sizeOf(context).width < 1200;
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
                    height: mobile ? 90 : _publicationCardFooterExtent,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 10, 0, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: mobile ? 35 : 40,
                            child: Text(
                              publication.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.43,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomLeft,
                              child: Text(
                                progress == null
                                    ? formatLabel
                                    : _resumeLabel(context, progress!),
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
            top: 4,
            right: 4,
            child: Material(
              key: Key('publication-details-${publication.id}'),
              color: Colors.black.withValues(alpha: .5),
              shape: const CircleBorder(),
              child: SizedBox.square(
                dimension: 32,
                child: _PublicationActionsButton(
                  publication: publication,
                  onOpen: onTap,
                  onDetails: onDetails,
                  compact: true,
                ),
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

  String _resumeLabel(BuildContext context, ReadingProgress progress) =>
      switch (progress.locator) {
        ComicPageLocator(:final pageIndex) => AppLocalizations.of(
          context,
        ).pageNumber(pageIndex + 1),
        PdfPageLocator(:final pageNumber) => AppLocalizations.of(
          context,
        ).pageNumber(pageNumber),
        TextOffsetLocator(:final chapterIndex) => AppLocalizations.of(
          context,
        ).chapterNumber(chapterIndex + 1),
        EpubCfiLocator() => AppLocalizations.of(context).continueReading,
      };
}

class _PublicationActionsButton extends ConsumerWidget {
  const _PublicationActionsButton({
    required this.publication,
    required this.onOpen,
    required this.onDetails,
    this.compact = false,
  });

  final Publication publication;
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
                foregroundColor: Colors.white,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              )
            : null,
        onSelected: (action) async {
          await _handlePublicationAction(
            context: context,
            ref: ref,
            publication: publication,
            onOpen: onOpen,
            onDetails: onDetails,
            action: action,
          );
        },
        itemBuilder: (context) =>
            _publicationActionMenuItems(context, publication),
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
}) async {
  final action = await showMenu<_PublicationAction>(
    context: context,
    position: position,
    items: _publicationActionMenuItems(context, publication),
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
  );
}

Future<void> _handlePublicationAction({
  required BuildContext context,
  required WidgetRef ref,
  required Publication publication,
  required VoidCallback onOpen,
  required VoidCallback onDetails,
  required _PublicationAction action,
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
  final collectionId = switch (action) {
    _PublicationAction.favorite => SystemBookCollections.favorites,
    _PublicationAction.readLater => SystemBookCollections.readLater,
    _PublicationAction.finished => SystemBookCollections.finished,
    _PublicationAction.collection ||
    _PublicationAction.repair ||
    _PublicationAction.delete => throw StateError('Handled above.'),
    _PublicationAction.open => throw StateError('Handled above.'),
    _PublicationAction.details => throw StateError('Handled above.'),
  };
  final repository = ref.read(bookCollectionRepositoryProvider);
  final ids = await repository.listPublicationIds(collectionId);
  if (ids.contains(publication.id)) {
    await repository.removePublication(collectionId, publication.id);
  } else {
    await repository.addPublication(collectionId, publication.id);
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
  Publication publication,
) => [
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
      EpubCfiLocator() => AppLocalizations.of(context).continueReading,
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(attribution),
        if (resumeLabel != null)
          Text(
            resumeLabel,
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
      ],
    );
  }
}
