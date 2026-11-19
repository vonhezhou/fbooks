import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_client.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/search/presentation/search_page.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AudiobookshelfSourcePage extends ConsumerStatefulWidget {
  const AudiobookshelfSourcePage({
    super.key,
    required this.source,
    this.embedded = false,
  });
  final LibrarySource source;
  final bool embedded;
  @override
  ConsumerState<AudiobookshelfSourcePage> createState() =>
      _AudiobookshelfSourcePageState();
}

class _AudiobookshelfSourcePageState
    extends ConsumerState<AudiobookshelfSourcePage> {
  List<AudiobookshelfLibrary> _libraries = const [];
  final _books = <CatalogBook>[];
  String? _library;
  int? _next;
  int _page = 0;
  bool _loading = false;
  bool _failed = false;
  MansouImportCancellation? _request;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _request?.isCancelled = true;
    super.dispose();
  }

  Future<void> _load({bool reset = true}) async {
    _request?.isCancelled = true;
    final request = _request = MansouImportCancellation();
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final client = ref.read(audiobookshelfClientProvider);
      if (_libraries.isEmpty) {
        final libraries = await client.libraries(widget.source, request);
        if (!mounted || request != _request) return;
        _libraries = libraries;
        if (!libraries.any((library) => library.id == _library)) {
          _library = libraries.firstOrNull?.id;
        }
      }
      final library = _library;
      final page = reset ? 0 : _next ?? _page;
      final result = library == null
          ? const AudiobookshelfPage([])
          : await client.browse(widget.source, library, request, page: page);
      if (!mounted || request != _request) return;
      setState(() {
        if (reset) _books.clear();
        final identities = _books.map((book) => book.identity).toSet();
        _books.addAll(
          result.books.where((book) => identities.add(book.identity)),
        );
        _page = page;
        _next = result.next;
      });
    } on MansouImportCancelled {
      // 后续请求接管界面。
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: fbooksAppBar(
        showWindowControls: !widget.embedded,
        title: Text(widget.source.name),
        actions: [
          IconButton(
            tooltip: l10n.searchBooks,
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: fbooksAppBar(
                    showWindowControls: !widget.embedded,
                    title: Text(widget.source.name),
                  ),
                  body: SearchPage(source: widget.source),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.retry,
            icon: const Icon(Icons.refresh),
            onPressed: _loading
                ? null
                : () {
                    _libraries = const [];
                    _load();
                  },
          ),
        ],
      ),
      body: Column(
        children: [
          if (_libraries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: DropdownButtonFormField<String>(
                key: ValueKey(_library),
                initialValue: _library,
                decoration: InputDecoration(
                  labelText: l10n.audiobookshelfLibraries,
                ),
                isExpanded: true,
                items: [
                  for (final library in _libraries)
                    DropdownMenuItem(
                      value: library.id,
                      child: Text(
                        library.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _loading
                    ? null
                    : (value) {
                        setState(() {
                          _library = value;
                          _books.clear();
                          _next = null;
                        });
                        _load();
                      },
              ),
            ),
          if (_loading) const LinearProgressIndicator(),
          if (_failed)
            TextButton(
              onPressed: () => _load(reset: _books.isEmpty),
              child: Text(l10n.sourceSearchFailed),
            ),
          Expanded(
            child: ListView(
              children: [
                for (final book in _books)
                  CatalogBookTile(key: ValueKey(book.identity), book: book),
                if (_next != null && !_failed)
                  TextButton(
                    onPressed: _loading ? null : () => _load(reset: false),
                    child: Text(l10n.searchMore),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
