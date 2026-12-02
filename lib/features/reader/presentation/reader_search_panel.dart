import 'dart:async';

import 'package:fbooks/application/reader/book_text_search.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class ReaderSearchController extends ChangeNotifier {
  ReaderSearchController({required this.source, required this.search});

  final BookSearchSource source;
  final BookTextSearch search;
  final hits = <BookSearchHit>[];
  String query = '';
  bool searching = false;
  bool limited = false;
  bool failed = false;
  bool cancelled = false;
  int scannedSections = 0;
  int? selectedIndex;
  bool _disposed = false;
  BookSearchRequest? _request;
  StreamSubscription<BookSearchUpdate>? _subscription;

  void submit(String value) {
    cancel(notify: false);
    query = value.trim();
    hits.clear();
    selectedIndex = null;
    scannedSections = 0;
    limited = false;
    failed = false;
    cancelled = false;
    searching = query.isNotEmpty;
    notifyListeners();
    if (!searching) return;
    final request = _request = BookSearchRequest();
    _subscription = search
        .search(source, query, request)
        .listen(
          (update) {
            if (request.isCancelled) return;
            hits.addAll(update.hits);
            scannedSections = update.scannedSections;
            limited = update.limited;
            notifyListeners();
          },
          onError: (Object error, StackTrace stack) {
            if (request.isCancelled) return;
            failed = true;
            searching = false;
            notifyListeners();
          },
          onDone: () {
            if (request.isCancelled) return;
            searching = false;
            notifyListeners();
          },
        );
  }

  void cancel({bool notify = true}) {
    _request?.cancel();
    unawaited(_subscription?.cancel());
    cancelled = searching;
    searching = false;
    if (notify && !_disposed) notifyListeners();
  }

  BookSearchHit select(int index) {
    selectedIndex = index;
    notifyListeners();
    return hits[index];
  }

  @override
  void dispose() {
    _disposed = true;
    cancel(notify: false);
    super.dispose();
  }
}

Future<void> showReaderSearch(
  BuildContext context, {
  required ReaderSearchController controller,
  required ValueChanged<BookSearchHit> onSelected,
}) async {
  await showReaderPanel(
    context,
    panel: ReaderPanel.contents,
    desktopKey: const Key('reader-search-desktop'),
    child: ReaderSearchPanel(controller: controller, onSelected: onSelected),
  );
  controller.cancel();
}

class ReaderSearchPanel extends StatefulWidget {
  const ReaderSearchPanel({
    super.key,
    required this.controller,
    required this.onSelected,
  });
  final ReaderSearchController controller;
  final ValueChanged<BookSearchHit> onSelected;

  @override
  State<ReaderSearchPanel> createState() => _ReaderSearchPanelState();
}

class _ReaderSearchPanelState extends State<ReaderSearchPanel> {
  late final _query = TextEditingController(text: widget.controller.query);

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _select(int index, {bool close = false}) {
    final hit = widget.controller.select(index);
    if (close) Navigator.of(context).pop();
    widget.onSelected(hit);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) {
      final state = widget.controller;
      final l10n = AppLocalizations.of(context);
      return Material(
        color: Theme.of(context).colorScheme.surface,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.searchInBook,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.close,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: TextField(
                  key: const Key('reader-search-query'),
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  onSubmitted: state.submit,
                  onChanged: (_) {
                    if (state.searching) state.cancel();
                  },
                  decoration: InputDecoration(
                    hintText: l10n.searchInBook,
                    suffixIcon: IconButton(
                      tooltip: l10n.searchSubmit,
                      onPressed: () => state.submit(_query.text),
                      icon: const Icon(Icons.search),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(l10n.bookSearchCount(state.hits.length)),
                    ),
                    if (state.searching)
                      IconButton(
                        tooltip: l10n.searchStop,
                        onPressed: state.cancel,
                        icon: const Icon(Icons.stop),
                      ),
                    IconButton(
                      key: const Key('reader-search-previous'),
                      tooltip: l10n.previous,
                      onPressed: state.hits.isEmpty
                          ? null
                          : () => _select(
                              ((state.selectedIndex ?? 0) - 1) %
                                  state.hits.length,
                            ),
                      icon: const Icon(Icons.keyboard_arrow_up),
                    ),
                    IconButton(
                      key: const Key('reader-search-next'),
                      tooltip: l10n.next,
                      onPressed: state.hits.isEmpty
                          ? null
                          : () => _select(
                              ((state.selectedIndex ?? -1) + 1) %
                                  state.hits.length,
                            ),
                      icon: const Icon(Icons.keyboard_arrow_down),
                    ),
                  ],
                ),
              ),
              if (state.searching)
                LinearProgressIndicator(
                  value: state.source.sectionCount == 0
                      ? null
                      : state.scannedSections / state.source.sectionCount,
                ),
              if (state.limited)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    l10n.bookSearchLimited(BookTextSearch.resultLimit),
                  ),
                ),
              if (state.failed)
                TextButton(
                  onPressed: () => state.submit(_query.text),
                  child: Text(l10n.bookSearchFailed),
                ),
              if (state.cancelled) Text(l10n.bookSearchStopped),
              if (!state.searching &&
                  !state.failed &&
                  !state.cancelled &&
                  state.query.isNotEmpty &&
                  state.hits.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(l10n.bookSearchNoResults),
                ),
              Expanded(
                child: ListView.builder(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: state.hits.length,
                  itemBuilder: (context, index) {
                    final hit = state.hits[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 24,
                      ),
                      key: Key('reader-search-hit-$index'),
                      selected: state.selectedIndex == index,
                      title: Text(
                        hit.snippet,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        hit.chapterTitle ??
                            l10n.pageProgress(
                              hit.sectionIndex + 1,
                              state.source.sectionCount,
                            ),
                      ),
                      onTap: () => _select(index, close: true),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
