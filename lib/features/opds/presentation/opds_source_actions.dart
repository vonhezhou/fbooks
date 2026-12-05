import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_url_credentials.dart';
import 'package:fbooks/application/opds/opds_source_manager.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<LibrarySource?> showOpdsSourceEditor(
  BuildContext context, {
  LibrarySource? source,
}) => showDialog<LibrarySource>(
  context: context,
  builder: (context) => _OpdsSourceEditor(source: source),
);

Future<bool> showOpdsSourceRemoval(
  BuildContext context,
  WidgetRef ref,
  LibrarySource source,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => FbooksDialog(
      destructive: true,
      title: Text(l10n.removeCatalogTitle),
      content: Text(l10n.removeCatalogDescription(source.name)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.remove),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  try {
    await ref.read(opdsSourceManagerProvider).remove(source);
    ref.invalidate(librarySourcesProvider);
    ref.invalidate(opdsCatalogProvider);
    return true;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is OpdsCatalogHasPublications
                ? l10n.catalogHasPublications
                : l10n.catalogSaveFailed,
          ),
        ),
      );
    }
    return false;
  }
}

class _OpdsSourceEditor extends ConsumerStatefulWidget {
  const _OpdsSourceEditor({this.source});

  final LibrarySource? source;

  @override
  ConsumerState<_OpdsSourceEditor> createState() => _OpdsSourceEditorState();
}

class _OpdsSourceEditorState extends ConsumerState<_OpdsSourceEditor> {
  late final _endpoint = TextEditingController(
    text: OpdsUrlCredentials.displayEndpoint(widget.source?.endpoint),
  );
  final _username = TextEditingController();
  final _password = TextEditingController();
  late final _name = TextEditingController(text: widget.source?.name);
  bool _loading = false;
  bool _saving = false;
  bool _credentialsLoaded = false;
  String? _error;
  OpdsUrlCredentials? _urlCredentials;

  @override
  void initState() {
    super.initState();
    _credentialsLoaded = widget.source == null;
    if (widget.source != null) {
      _loading = true;
      _loadCredentials();
    }
  }

  Future<void> _loadCredentials() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final credentials = await ref
          .read(opdsCredentialsRepositoryProvider)
          .load(widget.source!.id);
      if (!mounted) return;
      _urlCredentials = credentials?.url;
      _username.text = credentials?.username ?? '';
      _password.text = credentials?.password ?? '';
      setState(() {
        _loading = false;
        _credentialsLoaded = true;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = AppLocalizations.of(context).catalogCredentialsLoadFailed;
        });
      }
    }
  }

  @override
  void dispose() {
    _endpoint.dispose();
    _username.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _loading || !_credentialsLoaded) return;
    final l10n = AppLocalizations.of(context);
    final endpointText = _endpoint.text.trim();
    final unchanged =
        widget.source != null &&
        endpointText ==
            OpdsUrlCredentials.displayEndpoint(widget.source!.endpoint);
    final endpoint = unchanged
        ? widget.source!.endpoint
        : Uri.tryParse(endpointText);
    final username = _username.text.trim();
    final password = _password.text;
    if ((!unchanged && endpointText.contains(OpdsUrlCredentials.displayMask)) ||
        endpoint == null ||
        !endpoint.hasAuthority ||
        endpoint.host.isEmpty ||
        endpoint.userInfo.isNotEmpty ||
        (endpoint.scheme != 'http' && endpoint.scheme != 'https') ||
        (username.isNotEmpty != password.isNotEmpty)) {
      setState(() => _error = l10n.validCatalogCredentialsRequired);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final source = LibrarySource(
      id: widget.source?.id ?? 'opds:$endpoint',
      kind: LibrarySourceKind.opds,
      name:
          _name.text.trim().isEmpty ||
              (widget.source?.name == widget.source?.endpoint?.host &&
                  _name.text.trim() == widget.source?.name)
          ? endpoint.host
          : _name.text.trim(),
      endpoint: endpoint,
    );
    try {
      final saved = await ref
          .read(opdsSourceManagerProvider)
          .save(
            source,
            username.isEmpty && _urlCredentials == null
                ? null
                : OpdsCredentials(
                    username: username,
                    password: password,
                    url:
                        unchanged ||
                            endpoint.origin ==
                                    widget.source?.endpoint?.origin &&
                                endpoint.toString().contains(
                                  OpdsUrlCredentials.marker,
                                )
                        ? _urlCredentials
                        : null,
                  ),
            creating: widget.source == null,
          );
      ref.invalidate(librarySourcesProvider);
      ref.invalidate(opdsCatalogProvider);
      ref.invalidate(sourceCoverHeadersProvider);
      if (mounted) Navigator.pop(context, saved);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is OpdsCatalogAlreadyExists
              ? l10n.catalogAlreadyExists
              : l10n.catalogSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: FbooksDialog(
        title: Text(
          widget.source == null
              ? l10n.connectOpdsCatalog
              : l10n.editOpdsCatalog,
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loading) const LinearProgressIndicator(),
                TextField(
                  controller: _endpoint,
                  enabled: !_loading && !_saving,
                  autofocus: widget.source == null,
                  decoration: InputDecoration(
                    labelText: l10n.catalogUrl,
                    hintText: 'https://example.com/opds',
                  ),
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _username,
                  enabled: !_loading && !_saving,
                  decoration: InputDecoration(labelText: l10n.usernameOptional),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  enabled: !_loading && !_saving,
                  decoration: InputDecoration(labelText: l10n.passwordOptional),
                  obscureText: true,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _name,
                  enabled: !_loading && !_saving,
                  decoration: InputDecoration(labelText: l10n.sourceName),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (!_credentialsLoaded && !_loading)
                  TextButton(
                    onPressed: _loadCredentials,
                    child: Text(l10n.opdsRetryCatalog),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _loading || _saving || !_credentialsLoaded
                ? null
                : _save,
            child: Text(widget.source == null ? l10n.connect : l10n.save),
          ),
        ],
      ),
    );
  }
}
