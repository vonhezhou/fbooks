import 'dart:async';

import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/library/presentation/publication_details_page.dart';
import 'package:fbooks/features/opds/presentation/opds_catalog_page.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:fbooks/features/sources/presentation/sources_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.source});
  final LibrarySource? source;
  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  final _groups = <String, CatalogSearchGroup>{};
  final _cancellations = <MansouImportCancellation>[];
  Set<String>? _scope;
  String? _internal;
  String _type = 'all';
  String _submitted = '';
  int _generation = 0;
  int _pending = 0;
  bool _stopped = false;
  bool _showHistory = true;
  bool _clearingHistory = false;
  final _loadingGroups = <String>{};
  final _failedCursors = <String, String?>{};

  @override
  void initState() {
    super.initState();
    if (widget.source == null) unawaited(_loadScope());
  }

  Future<void> _loadScope() async {
    try {
      await ref.read(librarySourcesProvider.future);
      final scope = await ref.read(searchScopeRepositoryProvider).load();
      if (mounted && _generation == 0 && _scope == null) {
        setState(() => _scope = scope);
      }
    } catch (_) {
      // 偏好不可用时仍可使用默认搜索范围。
    }
  }

  @override
  void dispose() {
    for (final cancellation in _cancellations) {
      cancellation.isCancelled = true;
    }
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<LibrarySource> _sources() => widget.source == null
      ? ref
                .read(librarySourcesProvider)
                .asData
                ?.value
                .where(
                  (item) =>
                      item.kind != LibrarySourceKind.local &&
                      item.kind != LibrarySourceKind.smb,
                )
                .toList() ??
            []
      : [widget.source!];

  void _stop() {
    for (final cancellation in _cancellations) {
      cancellation.isCancelled = true;
    }
    _cancellations.clear();
    _generation++;
    _pending = 0;
    _loadingGroups.clear();
  }

  void _search({bool recordHistory = true}) {
    final source = widget.source;
    if (source?.kind == LibrarySourceKind.mansou && _internal != null) {
      final available = ref
          .read(catalogRemoteSourcesProvider(source!))
          .asData
          ?.value;
      if (available != null && !_hasInternal(available)) return;
    }
    final query = recordHistory ? _query.text.trim() : _submitted;
    if (query.isEmpty) return;
    _stop();
    setState(() {
      _submitted = query;
      _groups.clear();
      _failedCursors.clear();
      _stopped = false;
      _showHistory = false;
    });
    if (recordHistory) unawaited(_recordHistory(query));
    final generation = _generation;
    for (final source in _sources().where(
      (source) =>
          _scope == null ||
          _scope!.contains(source.id) ||
          _scope!.any((key) => _scopeForSource(key, source.id)),
    )) {
      unawaited(_run(source, generation));
    }
  }

  Future<void> _recordHistory(String query) async {
    try {
      await ref.read(searchHistoryProvider.notifier).record(query);
    } catch (_) {
      if (mounted) _historySaveFailed();
    }
  }

  Future<void> _clearHistory() async {
    setState(() => _clearingHistory = true);
    try {
      await ref.read(searchHistoryProvider.notifier).clear();
    } catch (_) {
      if (mounted) _historySaveFailed();
    } finally {
      if (mounted) setState(() => _clearingHistory = false);
    }
  }

  void _historySaveFailed() => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(AppLocalizations.of(context).searchHistorySaveFailed),
    ),
  );

  Future<void> _run(
    LibrarySource source,
    int generation, {
    CatalogSearchGroup? previous,
  }) async {
    final cancellation = MansouImportCancellation();
    _cancellations.add(cancellation);
    final groupId = previous?.id;
    final prefix = '${source.id}:comic:';
    final isComic = previous?.id.startsWith(prefix) ?? false;
    final sourceKey = previous == null || previous.id == source.id
        ? _internal
        : previous.id.substring(
            (isComic ? prefix : '${source.id}:novel:').length,
          );
    final request = CatalogSearchRequest(
      keyword: _submitted,
      source: source,
      sourceKey: source.kind == LibrarySourceKind.mansou ? sourceKey : null,
      selectedSources: _scope == null || _scope!.contains(source.id)
          ? null
          : {
              for (final key in _scope!.where(
                (key) => _scopeForSource(key, source.id),
              ))
                '${Uri.parse(key).host}:${Uri.parse(key).pathSegments.last}',
            },
      comics: previous == null || previous.id == source.id
          ? _type == 'comic'
          : source.kind == LibrarySourceKind.mansou && isComic,
      novels: previous == null || previous.id == source.id
          ? _type == 'book'
          : source.kind == LibrarySourceKind.mansou && !isComic,
      next: previous?.error == null ? previous?.next : _failedCursors[groupId],
    );
    if (groupId != null) _failedCursors[groupId] = request.next;
    setState(() {
      _pending++;
      if (groupId != null) _loadingGroups.add(groupId);
    });
    try {
      await for (final group
          in ref.read(sourceCatalogProvider).search(request, cancellation)) {
        if (!mounted || generation != _generation) return;
        final books = group.books
            .where(
              (book) =>
                  _type == 'all' ||
                  (_type == 'comic' ? book.isComic : !book.isComic),
            )
            .toList();
        setState(() {
          final old = _groups[group.id];
          if (groupId == source.id && group.error == null) {
            _groups.remove(groupId);
          }
          final merged = previous == null ? books : [...?old?.books, ...books];
          final navigation = previous == null
              ? group.navigation
              : [...?old?.navigation, ...group.navigation];
          _groups[group.id] = CatalogSearchGroup(
            id: group.id,
            source: source,
            label: group.label,
            books: {for (final book in merged) book.identity: book}.values
                .toList(),
            navigation: {for (final link in navigation) link.href: link}.values
                .toList(),
            next: group.error == null ? group.next : previous?.next,
            error: group.error,
            browseOnly: group.browseOnly,
          );
        });
      }
    } catch (error) {
      if (!mounted || generation != _generation || cancellation.isCancelled) {
        return;
      }
      setState(
        () => _groups[groupId ?? source.id] = CatalogSearchGroup(
          id: groupId ?? source.id,
          source: source,
          label: previous?.label ?? source.name,
          books: previous?.books ?? const [],
          navigation: previous?.navigation ?? const [],
          next: previous?.next,
          error: error,
        ),
      );
    } finally {
      _cancellations.remove(cancellation);
      if (mounted && generation == _generation) {
        setState(() {
          _pending--;
          if (groupId != null) _loadingGroups.remove(groupId);
        });
      }
    }
  }

  bool _hasInternal(List<CatalogRemoteSource> items) => items.any(
    (item) => item.key == _internal && item.comic == (_type == 'comic'),
  );

  Set<String> _unavailableScopeKeys(
    LibrarySource source,
    List<CatalogRemoteSource> items,
  ) {
    final valid = items.map((item) => _remoteScopeKey(source, item)).toSet();
    return {
      for (final key in _scope ?? const <String>{})
        if (_scopeForSource(key, source.id) && !valid.contains(key)) key,
    };
  }

  Future<void> _chooseScope() async {
    final sources = _sources();
    final l10n = AppLocalizations.of(context);
    final selected = _scope == null
        ? {'library', ...sources.map((item) => item.id)}
        : {..._scope!};
    selected.removeWhere(
      (key) =>
          key != 'library' &&
          !sources.any(
            (source) => key == source.id || _scopeForSource(key, source.id),
          ),
    );
    for (final source in sources.where(
      (source) => source.kind == LibrarySourceKind.mansou,
    )) {
      final available = ref
          .read(catalogRemoteSourcesProvider(source))
          .asData
          ?.value;
      if (available != null) {
        selected.removeAll(_unavailableScopeKeys(source, available));
      }
    }
    final expanded = <String>{};
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => FbooksDialog(
          title: Text(l10n.searchScope),
          content: SizedBox(
            width: 440,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .45,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(l10n.library),
                      value: selected.contains('library'),
                      onChanged: (value) => update(() {
                        if (value == true) {
                          selected.add('library');
                        } else {
                          selected.remove('library');
                        }
                      }),
                    ),
                    for (final source in sources)
                      if (source.kind != LibrarySourceKind.mansou)
                        CheckboxListTile(
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(source.name),
                          value: selected.contains(source.id),
                          onChanged: (value) => update(() {
                            if (value == true) {
                              selected.add(source.id);
                            } else {
                              selected.remove(source.id);
                            }
                          }),
                        )
                      else
                        ExpansionTile(
                          title: Text(source.name),
                          subtitle: Text(source.endpoint?.host ?? 'Mansou'),
                          leading: Checkbox(
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            tristate: true,
                            value: selected.contains(source.id)
                                ? true
                                : selected.any(
                                    (key) => _scopeForSource(key, source.id),
                                  )
                                ? null
                                : false,
                            onChanged: (value) => update(() {
                              selected.removeWhere(
                                (key) => _scopeForSource(key, source.id),
                              );
                              if (value == true) {
                                selected.add(source.id);
                              } else {
                                selected.remove(source.id);
                              }
                            }),
                          ),
                          onExpansionChanged: (value) => update(() {
                            if (value) {
                              expanded.add(source.id);
                            } else {
                              expanded.remove(source.id);
                            }
                          }),
                          children: [
                            if (expanded.contains(source.id))
                              Consumer(
                                builder: (context, ref, _) => ref
                                    .watch(catalogRemoteSourcesProvider(source))
                                    .when(
                                      data: (items) => Column(
                                        children: [
                                          for (final item in items)
                                            CheckboxListTile(
                                              controlAffinity:
                                                  ListTileControlAffinity
                                                      .leading,
                                              title: Text(item.name),
                                              subtitle: Text(
                                                item.comic
                                                    ? l10n.sourceComics
                                                    : l10n.sourceBooks,
                                              ),
                                              value:
                                                  selected.contains(
                                                    source.id,
                                                  ) ||
                                                  selected.contains(
                                                    _remoteScopeKey(
                                                      source,
                                                      item,
                                                    ),
                                                  ),
                                              onChanged: (value) => update(() {
                                                if (selected.remove(
                                                  source.id,
                                                )) {
                                                  selected.addAll(
                                                    items.map(
                                                      (item) => _remoteScopeKey(
                                                        source,
                                                        item,
                                                      ),
                                                    ),
                                                  );
                                                }
                                                if (value == true) {
                                                  selected.add(
                                                    _remoteScopeKey(
                                                      source,
                                                      item,
                                                    ),
                                                  );
                                                } else {
                                                  selected.remove(
                                                    _remoteScopeKey(
                                                      source,
                                                      item,
                                                    ),
                                                  );
                                                }
                                              }),
                                            ),
                                        ],
                                      ),
                                      loading: () =>
                                          const LinearProgressIndicator(),
                                      error: (_, _) => TextButton(
                                        onPressed: () => ref.invalidate(
                                          catalogRemoteSourcesProvider(source),
                                        ),
                                        child: Text(l10n.retry),
                                      ),
                                    ),
                              ),
                          ],
                        ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selected),
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _scope = result);
    try {
      await ref.read(searchScopeRepositoryProvider).save(result);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.catalogSaveFailed)));
      }
    }
    if (!mounted) return;
    if (_submitted.isNotEmpty) _search(recordHistory: false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sources = ref.watch(librarySourcesProvider);
    final local = ref.watch(libraryPublicationsProvider);
    final history = ref.watch(searchHistoryProvider);
    final keyword = _submitted.toLowerCase();
    final libraryResults =
        local.asData?.value
            .where(
              (book) =>
                  (book.title.toLowerCase().contains(keyword) ||
                      book.authors.any(
                        (author) => author.toLowerCase().contains(keyword),
                      )) &&
                  (_type == 'all' ||
                      (_type == 'comic'
                          ? book.format == PublicationFormat.comicArchive
                          : book.format != PublicationFormat.comicArchive)),
            )
            .toList() ??
        [];
    final showLibrary =
        widget.source == null &&
        (_scope == null || _scope!.contains('library'));
    final internalSources = widget.source?.kind != LibrarySourceKind.mansou
        ? null
        : ref.watch(catalogRemoteSourcesProvider(widget.source!));
    final unavailableInternal =
        _internal != null &&
        internalSources?.asData != null &&
        !_hasInternal(internalSources!.asData!.value);
    var unavailableScope = false;
    for (final source in _sources().where(
      (source) =>
          source.kind == LibrarySourceKind.mansou &&
          _scope?.any((key) => _scopeForSource(key, source.id)) == true,
    )) {
      final available = ref
          .watch(catalogRemoteSourcesProvider(source))
          .asData
          ?.value;
      if (available != null &&
          _unavailableScopeKeys(source, available).isNotEmpty) {
        unavailableScope = true;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            pageHorizontalPadding(context),
            16,
            pageHorizontalPadding(context),
            8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (MediaQuery.sizeOf(context).width >= 1200 &&
                  widget.source == null) ...[
                Text(
                  l10n.searchTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _query,
                      onSubmitted: (_) => _search(),
                      onChanged: (value) => setState(() {
                        if (value.isEmpty) _showHistory = true;
                      }),
                      decoration: InputDecoration(
                        hintText:
                            widget.source?.kind == LibrarySourceKind.kavita
                            ? l10n.kavitaSearchPrompt
                            : l10n.searchPrompt,
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _query.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: l10n.clearSearch,
                                icon: const Icon(Icons.clear),
                                onPressed: () => setState(() {
                                  _query.clear();
                                  _showHistory = true;
                                }),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: l10n.searchHistory,
                    onPressed: () => setState(() {
                      _showHistory = !_showHistory;
                    }),
                    icon: const Icon(Icons.history),
                  ),
                  IconButton.filled(
                    tooltip: l10n.searchSubmit,
                    onPressed: sources.isLoading && widget.source == null
                        ? null
                        : _search,
                    icon: const Icon(Icons.search),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (widget.source == null)
                    ActionChip(
                      avatar: const Icon(Icons.filter_list),
                      label: Text(
                        _scope == null
                            ? l10n.searchAllSources
                            : '${l10n.searchScope} (${_scope!.length})',
                      ),
                      onPressed: _chooseScope,
                    ),
                  for (final type in [
                    ('all', l10n.sourceAllTypes),
                    ('book', l10n.sourceBooks),
                    ('comic', l10n.sourceComics),
                  ])
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(type.$2),
                      selected: _type == type.$1,
                      onSelected: (_) {
                        setState(() {
                          _type = type.$1;
                          _internal = null;
                        });
                        if (_submitted.isNotEmpty) {
                          _search(recordHistory: false);
                        }
                      },
                    ),
                ],
              ),
              if (internalSources != null)
                internalSources.when(
                  data: (items) => DropdownButtonFormField<String>(
                    initialValue: _internal == null ? '' : '$_type:$_internal',
                    key: ValueKey('$_type:$_internal:${items.length}'),
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l10n.sourceChoose),
                    items: [
                      DropdownMenuItem(value: '', child: Text(l10n.allSources)),
                      if (unavailableInternal)
                        DropdownMenuItem(
                          value: '$_type:$_internal',
                          enabled: false,
                          child: Text(
                            l10n.mansouSearchSelectionUnavailable,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      for (final item in items.where(
                        (item) =>
                            _type == 'all' ||
                            (_type == 'comic' ? item.comic : !item.comic),
                      ))
                        DropdownMenuItem(
                          value: '${item.comic ? 'comic' : 'book'}:${item.key}',
                          child: Text(
                            item.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _internal = value == null || value.isEmpty
                            ? null
                            : value.substring(value.indexOf(':') + 1);
                        if (value?.isNotEmpty == true) {
                          _type = value!.startsWith('comic:')
                              ? 'comic'
                              : 'book';
                        }
                      });
                      if (_submitted.isNotEmpty) {
                        _search(recordHistory: false);
                      }
                    },
                  ),
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => TextButton(
                    onPressed: () => ref.invalidate(
                      catalogRemoteSourcesProvider(widget.source!),
                    ),
                    child: Text(l10n.sourceSearchFailed),
                  ),
                ),
              if (sources.hasError && widget.source == null)
                TextButton(
                  onPressed: () => ref.invalidate(librarySourcesProvider),
                  child: Text(l10n.catalogListLoadFailed),
                ),
            ],
          ),
        ),
        if (unavailableInternal || unavailableScope)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: pageHorizontalPadding(context),
              vertical: 8,
            ),
            child: Text(l10n.mansouSearchSelectionUnavailable),
          ),
        if (_pending > 0) const LinearProgressIndicator(),
        Expanded(
          child: _submitted.isEmpty || _showHistory
              ? history.when(
                  data: (queries) => queries.isEmpty
                      ? Center(
                          child: Text(
                            widget.source?.kind == LibrarySourceKind.kavita
                                ? l10n.kavitaSearchPrompt
                                : l10n.searchPrompt,
                          ),
                        )
                      : ListView(
                          padding: EdgeInsets.symmetric(
                            horizontal: pageHorizontalPadding(context),
                            vertical: 12,
                          ),
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.searchHistory,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ),
                                TextButton(
                                  onPressed: _clearingHistory
                                      ? null
                                      : _clearHistory,
                                  child: Text(l10n.clearSearchHistory),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final query in queries)
                                  ActionChip(
                                    label: Text(
                                      query,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onPressed: () {
                                      _query.text = query;
                                      _search();
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Center(
                    child: TextButton(
                      onPressed: () => ref.invalidate(searchHistoryProvider),
                      child: Text(l10n.searchHistoryLoadFailed),
                    ),
                  ),
                )
              : ListView(
                  controller: _scroll,
                  padding: EdgeInsets.symmetric(
                    horizontal: pageHorizontalPadding(context),
                    vertical: 12,
                  ),
                  children: [
                    if (showLibrary) ...[
                      Text(
                        l10n.library,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (local.isLoading) const LinearProgressIndicator(),
                      if (local.hasError)
                        TextButton(
                          onPressed: () =>
                              ref.invalidate(libraryPublicationsProvider),
                          child: Text(l10n.retry),
                        ),
                      if (libraryResults.isEmpty && local.hasValue)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(l10n.sourceNoResults),
                        ),
                      for (final book in libraryResults)
                        ListTile(
                          leading: const Icon(Icons.menu_book_outlined),
                          title: Text(book.title),
                          subtitle: Text(book.authors.join(', ')),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  PublicationDetailsPage(publication: book),
                            ),
                          ),
                        ),
                      const Divider(),
                    ],
                    for (final group in _groups.values) ...[
                      Text(
                        group.source.name == group.label
                            ? group.label
                            : '${group.source.name} · ${group.label}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (group.browseOnly)
                        ListTile(
                          title: Text(l10n.sourceBrowseOnly),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => openSource(context, group.source),
                        ),
                      for (final book in group.books)
                        CatalogBookTile(book: book),
                      for (final link in group.navigation)
                        ListTile(
                          leading: const Icon(Icons.folder_outlined),
                          title: Text(link.title),
                          subtitle: Text(l10n.browse),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => OpdsCatalogPage(
                                source: group.source,
                                endpoint: link.href,
                              ),
                            ),
                          ),
                        ),
                      if (group.books.isEmpty &&
                          group.navigation.isEmpty &&
                          group.error == null &&
                          !group.browseOnly)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(l10n.sourceNoResults),
                        ),
                      if (group.error != null)
                        Text(
                          l10n.sourceSearchFailed,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      if (group.error != null || group.next != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _loadingGroups.contains(group.id)
                                ? null
                                : () => _run(
                                    group.source,
                                    _generation,
                                    previous: group,
                                  ),
                            child: Text(
                              group.error != null
                                  ? l10n.retry
                                  : l10n.searchMore,
                            ),
                          ),
                        ),
                      const Divider(),
                    ],
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        _pending > 0
                            ? l10n.sourcePending
                            : _stopped
                            ? l10n.sourceCancelSearch
                            : l10n.sourceSearchDone,
                      ),
                    ),
                    if (_pending > 0)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => setState(() {
                            _stop();
                            _stopped = true;
                          }),
                          child: Text(l10n.searchStop),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

bool _scopeForSource(String key, String sourceId) {
  final uri = Uri.tryParse(key);
  return uri?.scheme == 'fbooks-search' &&
      uri!.pathSegments.length == 2 &&
      uri.pathSegments.first == sourceId;
}

String _remoteScopeKey(LibrarySource source, CatalogRemoteSource item) => Uri(
  scheme: 'fbooks-search',
  host: item.comic ? 'comic' : 'novel',
  pathSegments: [source.id, item.key],
).toString();
