import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_account.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MansouSourceCookiesPage extends ConsumerStatefulWidget {
  const MansouSourceCookiesPage({
    super.key,
    required this.server,
    required this.source,
  });
  final LibrarySource server;
  final MansouManagedSource source;
  @override
  ConsumerState<MansouSourceCookiesPage> createState() => _CookiesState();
}

class _CookiesState extends ConsumerState<MansouSourceCookiesPage> {
  final _form = GlobalKey<FormState>();
  final _url = TextEditingController(), _text = TextEditingController();
  MansouImportCancellation? _request;
  List<MansouStoredCookie>? _items;
  bool _busy = false;
  Object? _error;
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _request?.isCancelled = true;
    _url.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_busy) return;
    await _run(null);
  }

  Future<void> _run(
    Future<void> Function(MansouSourceAccountClient, MansouImportCancellation)?
    action,
  ) async {
    final request = _request = MansouImportCancellation();
    final client = ref.read(mansouSourceAccountClientProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action?.call(client, request);
      request.check();
      final result = await client.cookies(
        widget.server,
        widget.source.key,
        request,
      );
      request.check();
      if (mounted) setState(() => _items = result);
    } on MansouImportCancelled {
      // 已发出的操作不自动重发；返回账号页后重新查询服务器状态。
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _items = null;
        });
      }
    } finally {
      if (mounted) {
        _text.clear();
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _import() async {
    if (_busy || !_form.currentState!.validate()) return;
    final url = Uri.parse(_url.text.trim()), text = _text.text;
    _text.clear();
    await _run(
      (client, request) => client.importCookies(
        widget.server,
        widget.source.key,
        url,
        text,
        request,
      ),
    );
  }

  Future<void> _clear() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.mansouClearCookies),
        content: Text(l10n.mansouAccountShared),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.mansouClearCookies),
          ),
        ],
      ),
    );
    if (yes != true || !mounted || _busy) return;
    await _run(
      (client, request) =>
          client.clearCookies(widget.server, widget.source.key, request),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: fbooksAppBar(
        title: Text(l10n.mansouSourceCookies),
        actions: [
          IconButton(
            tooltip: l10n.retry,
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                widget.source.name,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(widget.server.name),
              Text(l10n.mansouAccountShared),
              Text(l10n.mansouCookieMetadataOnly),
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                Text(switch (_error) {
                  MansouRequestException(statusCode: 401) =>
                    l10n.mansouAuthenticationFailed,
                  _ => l10n.mansouMutationUnknown,
                }),
              if (_items == null && !_busy)
                TextButton(onPressed: _refresh, child: Text(l10n.retry)),
              for (final item in _items ?? <MansouStoredCookie>[])
                ListTile(title: Text(item.name), subtitle: Text(item.domain)),
              if (_items?.isEmpty == true) Text(l10n.mansouNoCookies),
              Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const ValueKey('cookie-url'),
                      controller: _url,
                      enabled: !_busy && _items != null,
                      decoration: InputDecoration(
                        labelText: l10n.mansouCookieUrl,
                      ),
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      autofillHints: const [],
                      validator: (value) {
                        final uri = Uri.tryParse(value?.trim() ?? '');
                        return uri != null &&
                                {'http', 'https'}.contains(uri.scheme) &&
                                uri.host.isNotEmpty &&
                                uri.userInfo.isEmpty
                            ? null
                            : l10n.mansouInvalidOperation;
                      },
                    ),
                    TextFormField(
                      key: const ValueKey('cookie-text'),
                      controller: _text,
                      enabled: !_busy && _items != null,
                      obscureText: true,
                      maxLength: 65536,
                      decoration: InputDecoration(
                        labelText: l10n.mansouCookieText,
                        counterText: '',
                      ),
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      autofillHints: const [],
                      validator: (value) => value?.trim().isNotEmpty == true
                          ? null
                          : l10n.mansouAccountFieldRequired,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      key: const ValueKey('cookie-import'),
                      onPressed: _busy || _items == null ? null : _import,
                      child: Text(l10n.mansouImportCookies),
                    ),
                    TextButton(
                      key: const ValueKey('cookie-clear'),
                      onPressed: _busy || _items == null ? null : _clear,
                      child: Text(l10n.mansouClearCookies),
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
