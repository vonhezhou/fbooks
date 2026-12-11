import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/search/presentation/search_page.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class KavitaSourcePage extends ConsumerStatefulWidget {
  const KavitaSourcePage({
    super.key,
    required this.source,
    this.embedded = false,
  });
  final LibrarySource source;
  final bool embedded;
  @override
  ConsumerState<KavitaSourcePage> createState() => _KavitaSourcePageState();
}

class _KavitaSourcePageState extends ConsumerState<KavitaSourcePage> {
  List<KavitaLibrary> _libraries = const [];
  final _books = <CatalogBook>[];
  String? _library;
  int? _next;
  int _page = 1;
  bool _loading = false;
  bool _failed = false;
  bool _authenticationFailed = false;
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
      _authenticationFailed = false;
    });
    try {
      final client = ref.read(kavitaClientProvider);
      if (_libraries.isEmpty) {
        final libraries = await client.libraries(widget.source, request);
        if (!mounted || request != _request) return;
        _libraries = libraries;
        if (!libraries.any((library) => library.id == _library)) {
          _library = libraries.firstOrNull?.id;
        }
      }
      final library = _library;
      final page = reset ? 1 : _next ?? _page;
      final result = library == null
          ? const KavitaPage([])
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
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _failed = true;
          _authenticationFailed =
              error is KavitaRequestException &&
              [401, 403].contains(error.statusCode);
        });
      }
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
                decoration: InputDecoration(labelText: l10n.kavitaLibraries),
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
              child: Text(
                _authenticationFailed
                    ? l10n.kavitaAuthenticationFailed
                    : l10n.sourceSearchFailed,
              ),
            ),
          if (!_loading && !_failed && _books.isEmpty && _next == null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.sourceNoResults),
            ),
          Expanded(
            child: ListView.builder(
              itemCount: _books.length + (_next != null && !_failed ? 1 : 0),
              itemBuilder: (context, index) => index < _books.length
                  ? CatalogBookTile(
                      key: ValueKey(_books[index].identity),
                      book: _books[index],
                    )
                  : TextButton(
                      onPressed: _loading ? null : () => _load(reset: false),
                      child: Text(l10n.searchMore),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
