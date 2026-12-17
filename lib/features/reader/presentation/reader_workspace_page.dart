import 'package:fbooks/features/audio/presentation/audio_book_page.dart';
import 'package:fbooks/features/reader/presentation/reader_pair_navigation.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/features/reader/presentation/reader_progress_gate.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/reader/presentation/comic_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/pdf_reader_page.dart';
import 'package:fbooks/features/reader/presentation/reader_pane_scope.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

bool canOpenPublicationReader(Publication book) {
  if (book.format == PublicationFormat.comicDirectory) return false;
  final catalog = catalogBookFromPublication(book);
  return catalog == null ||
      catalog.canReadOnline ||
      book.assets.any((asset) => asset.kind.isReadableLocalFile);
}

Future<void> openReaderWorkspace(
  BuildContext context,
  Publication publication,
) async {
  if (!canOpenPublicationReader(publication)) return;
  final container = ProviderScope.containerOf(context, listen: false);
  final navigator = Navigator.of(context);
  // 各入口可能仍持有旧进度，在建立阅读器前重新读取持久化位置。
  container.invalidate(readingProgressProvider(publication.id));
  final route = MaterialPageRoute<void>(
    builder: (_) => ReaderWorkspacePage(publication: publication),
  );
  await navigator.push(route);
  await route.completed;
  // 窗口变化可能卸载原书库；路由结束后一并刷新先后打开过的伴读书进度。
  if (navigator.mounted) {
    container.invalidate(readingProgressProvider);
  }
}

/// 在同一路由内保留阅读器，切换布局或关闭另一本书时保留存活实例。
class ReaderWorkspacePage extends ConsumerStatefulWidget {
  const ReaderWorkspacePage({super.key, required this.publication});
  final Publication publication;

  @override
  ConsumerState<ReaderWorkspacePage> createState() =>
      _ReaderWorkspacePageState();
}

class _ReaderWorkspacePageState extends ConsumerState<ReaderWorkspacePage> {
  late final List<Publication> _books = [widget.publication];
  late String _active = widget.publication.id;
  final _focus = <String, FocusScopeNode>{};
  late final _navigation = ReaderPairNavigation(widget.publication.id);

  @override
  void dispose() {
    _navigation.dispose();
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _activate(String id) {
    if (_active == id) return;
    _navigation.activate(id);
    setState(() => _active = id);
    _focus[id]?.requestFocus();
  }

  void _close(String id) {
    if (_books.length == 1) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _books.removeWhere((book) => book.id == id);
      if (_active == id) _active = _books.single.id;
    });
    if (_navigation.enabled) _navigation.toggle();
    _navigation.activate(_active);
    final closedFocus = _focus.remove(id);
    WidgetsBinding.instance.addPostFrameCallback((_) => closedFocus?.dispose());
    _focus[_active]?.requestFocus();
  }

  Future<void> _openCompanion() async {
    final route = DialogRoute<Publication>(
      context: context,
      builder: (_) =>
          _CompanionPicker(excluded: _books.map((b) => b.id).toSet()),
    );
    final book = await Navigator.of(context).push(route);
    // 等选择面板完成焦点恢复，再激活新窗格。
    await route.completed;
    if (book == null || !mounted || _books.length != 1) return;
    ref.invalidate(readingProgressProvider(book.id));
    setState(() {
      _books.add(book);
      _active = book.id;
      _navigation.activate(book.id);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus[book.id]?.requestFocus();
    });
  }

  Widget _reader(Publication book) => switch (book.format) {
    PublicationFormat.audio => AudioBookPage(
      publicationId: book.id,
      title: book.title,
    ),
    PublicationFormat.comicArchive => ComicReaderPage(
      publicationId: book.id,
      title: book.title,
    ),
    PublicationFormat.pdf => PdfReaderPage(
      publicationId: book.id,
      title: book.title,
    ),
    PublicationFormat.epub ||
    PublicationFormat.mobi ||
    PublicationFormat.fb2 ||
    PublicationFormat.markdown ||
    PublicationFormat.html ||
    PublicationFormat.text => FlowReaderPage(
      publicationId: book.id,
      title: book.title,
    ),
    PublicationFormat.comicDirectory => throw StateError(
      'Unsupported comic directory',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final paired = _books.length == 2;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: paired
          ? fbooksAppBar(
              title: Text(l10n.parallelReading),
              actions: [
                ListenableBuilder(
                  listenable: _navigation,
                  builder: (context, _) => IconButton(
                    key: const Key('reader-pair-navigation'),
                    tooltip: _navigation.enabled
                        ? l10n.pairedNavigationDisable
                        : l10n.pairedNavigationEnable,
                    isSelected: _navigation.enabled,
                    icon: Icon(
                      _navigation.enabled ? Icons.link : Icons.link_off,
                    ),
                    onPressed: _navigation.toggle,
                  ),
                ),
                IconButton(
                  key: const Key('reader-close-active-pane'),
                  tooltip: l10n.closeActiveBook,
                  onPressed: () => _close(_active),
                  icon: const Icon(Icons.close),
                ),
              ],
            )
          : null,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final split = paired && constraints.maxWidth >= 900;
          final paneWidth = split
              ? (constraints.maxWidth - 2) / 2
              : constraints.maxWidth;
          return Column(
            children: [
              if (paired)
                Row(
                  children: [
                    for (final book in _books)
                      Expanded(
                        child: TextButton(
                          key: ValueKey('reader-select-${book.id}'),
                          style: TextButton.styleFrom(
                            backgroundColor: _active == book.id
                                ? Theme.of(context)
                                      .colorScheme
                                      .secondaryContainer
                                : null,
                          ),
                          onPressed: () => _activate(book.id),
                          child: Text(
                            book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                  ],
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, body) => Stack(
                    children: [
                      if (split)
                        Positioned(
                          left: paneWidth,
                          top: 0,
                          bottom: 0,
                          width: 2,
                          child: ColoredBox(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                      for (final (index, book) in _books.indexed)
                        Positioned(
                          key: ValueKey(book.id),
                          top: 0,
                          bottom: 0,
                          left: split ? index * (paneWidth + 2) : 0,
                          width: paneWidth,
                          child: Offstage(
                            offstage: !split && _active != book.id,
                            child: TickerMode(
                              enabled: split || _active == book.id,
                              child: MediaQuery(
                                data: MediaQuery.of(context).copyWith(
                                  size: Size(paneWidth, body.maxHeight),
                                ),
                                child: ReaderPaneScope(
                                  navigation: _navigation,
                                  publicationId: book.id,
                                  active: _active == book.id,
                                  paired: paired,
                                  onClose: () => _close(book.id),
                                  onOpenCompanion:
                                      paired ||
                                          book.format == PublicationFormat.audio
                                      ? null
                                      : _openCompanion,
                                  child: FocusScope(
                                    node: _focus.putIfAbsent(
                                      book.id,
                                      () => FocusScopeNode(),
                                    ),
                                    canRequestFocus:
                                        split || _active == book.id,
                                    onFocusChange: (focused) {
                                      if (focused && _active != book.id) {
                                        _activate(book.id);
                                      }
                                    },
                                    child: Listener(
                                      onPointerDown: (_) => _activate(book.id),
                                      onPointerSignal: (event) {
                                        if (event is PointerScrollEvent) {
                                          _activate(book.id);
                                        }
                                      },
                                      child: canSyncProgress(book)
                                          ? ReaderProgressGate(
                                              id: book.id,
                                              child: _reader(book),
                                            )
                                          : _reader(book),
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
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CompanionPicker extends ConsumerStatefulWidget {
  const _CompanionPicker({required this.excluded});
  final Set<String> excluded;
  @override
  ConsumerState<_CompanionPicker> createState() => _CompanionPickerState();
}

class _CompanionPickerState extends ConsumerState<_CompanionPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final books = ref.watch(libraryPublicationsProvider);
    return FbooksDialog(
      title: Text(l10n.openCompanionBook),
      content: SizedBox(
        width: 480,
        height: MediaQuery.sizeOf(context).height * .55,
        child: Column(
          children: [
            TextField(
              key: const Key('reader-companion-search'),
              decoration: InputDecoration(hintText: l10n.searchLibrary),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
            Expanded(
              child: books.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: TextButton(
                    onPressed: () =>
                        ref.invalidate(libraryPublicationsProvider),
                    child: Text(l10n.retry),
                  ),
                ),
                data: (all) {
                  final matches = all
                      .where(
                        (book) =>
                            !widget.excluded.contains(book.id) &&
                            book.format != PublicationFormat.audio &&
                            canOpenPublicationReader(book) &&
                            '${book.title} ${book.authors.join(' ')}'
                                .toLowerCase()
                                .contains(_query),
                      )
                      .toList();
                  if (matches.isEmpty) {
                    return Center(child: Text(l10n.noCompanionBooks));
                  }
                  return ListView.builder(
                    itemCount: matches.length,
                    itemBuilder: (context, index) {
                      final book = matches[index];
                      return ListTile(
                        key: ValueKey('reader-companion-${book.id}'),
                        title: Text(
                          book.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(book.authors.join(', ')),
                        onTap: () => Navigator.of(context).pop(book),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
