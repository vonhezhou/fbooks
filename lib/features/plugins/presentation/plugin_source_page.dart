import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/plugins/http_plugin_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PluginSourcePage extends ConsumerStatefulWidget {
  const PluginSourcePage({
    super.key,
    required this.source,
    this.embedded = false,
  });
  final LibrarySource source;
  final bool embedded;
  @override
  ConsumerState<PluginSourcePage> createState() => _PluginSourcePageState();
}

class _PluginSourcePageState extends ConsumerState<PluginSourcePage> {
  final _query = TextEditingController();
  final _books = <CatalogBook>[];
  MansouImportCancellation? _request;
  String _keyword = '';
  String? _next;
  bool _busy = false, _failed = false, _authFailed = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _request?.isCancelled = true;
    _query.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    _request?.isCancelled = true;
    final token = _request = MansouImportCancellation();
    if (!more) {
      _keyword = _query.text.trim();
      _books.clear();
      _next = null;
    }
    setState(() {
      _busy = true;
      _failed = false;
      _authFailed = false;
    });
    try {
      final result = await ref
          .read(sourceCatalogProvider)
          .search(
            CatalogSearchRequest(
              source: widget.source,
              keyword: _keyword,
              next: more ? _next : null,
            ),
            token,
          )
          .single;
      if (!mounted || token != _request) return;
      final ids = _books.map((b) => b.identity).toSet();
      setState(() {
        _books.addAll(result.books.where((b) => ids.add(b.identity)));
        _next = result.next;
      });
    } on MansouImportCancelled {
      /* 新请求接管。 */
    } catch (error) {
      if (mounted && token == _request) {
        setState(() {
          _failed = true;
          _authFailed =
              error is PluginRequestException &&
              [401, 403].contains(error.status);
        });
      }
    } finally {
      if (mounted && token == _request) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: fbooksAppBar(
        showWindowControls: !widget.embedded,
        title: Text(widget.source.name),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _query,
              decoration: InputDecoration(
                labelText: l10n.searchBooks,
                suffixIcon: IconButton(
                  onPressed: () => _load(),
                  icon: const Icon(Icons.search),
                ),
              ),
              onSubmitted: (_) => _load(),
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_failed)
            TextButton(
              onPressed: () => _load(more: _books.isNotEmpty && _next != null),
              child: Text(
                _authFailed ? l10n.pluginAuthFailed : l10n.sourceSearchFailed,
              ),
            ),
          if (!_busy && !_failed && _books.isEmpty) Text(l10n.sourceNoResults),
          Expanded(
            child: ListView(
              children: [
                for (final book in _books)
                  CatalogBookTile(key: ValueKey(book.identity), book: book),
                if (_next != null && !_failed)
                  TextButton(
                    onPressed: _busy ? null : () => _load(more: true),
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
