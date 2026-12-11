import 'package:fbooks/application/kavita/kavita_credentials.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/kavita/kavita_source_manager.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/credentials/credential_storage_exception.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

final _logger = Logger('ui.kavita_source_editor');

Future<LibrarySource?> showKavitaSourceEditor(
  BuildContext context, {
  LibrarySource? source,
}) => showDialog<LibrarySource>(
  context: context,
  builder: (context) => _KavitaSourceEditor(source: source),
);

class _KavitaSourceEditor extends ConsumerStatefulWidget {
  const _KavitaSourceEditor({this.source});
  final LibrarySource? source;

  @override
  ConsumerState<_KavitaSourceEditor> createState() =>
      _KavitaSourceEditorState();
}

class _KavitaSourceEditorState extends ConsumerState<_KavitaSourceEditor> {
  late final _endpoint = TextEditingController(
    text: widget.source?.endpoint.toString(),
  );
  final _token = TextEditingController();
  late final _name = TextEditingController(text: widget.source?.name);
  bool _loaded = false;
  bool _loading = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loaded = widget.source == null;
    if (!_loaded) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await ref
          .read(kavitaTokenRepositoryProvider)
          .load(widget.source!.id);
      String? resolved;
      try {
        resolved = resolveKavitaToken(widget.source!, token);
      } on KavitaRequestException {
        /* 地址绑定不明时允许重新输入，不自动发送旧密钥。 */
      }
      if (mounted) {
        setState(() {
          _token.text = resolved ?? '';
          _loaded = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = AppLocalizations.of(context)
                  .catalogCredentialsLoadFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _endpoint.dispose();
    _token.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_loaded) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final l10n = AppLocalizations.of(context);
    if (_token.text.trim().isEmpty) {
      setState(() {
        _saving = false;
        _error = l10n.kavitaTokenRequired;
      });
      return;
    }
    try {
      final source = await ref
          .read(kavitaSourceManagerProvider)
          .save(
            _endpoint.text,
            _token.text,
            previous: widget.source,
            name: _name.text,
          );
      ref.invalidate(librarySourcesProvider);
      ref.invalidate(kavitaCoverBytesProvider);
      ref.invalidate(catalogRemoteSourcesProvider);
      if (mounted) Navigator.pop(context, source);
    } catch (error) {
      _logger.warning(
        'Kavita source save failed: errorType=${error.runtimeType}.',
      );
      if (mounted) {
        setState(() {
          _saving = false;
          _error = switch (error) {
            FormatException() => l10n.mansouInvalidServerUrl,
            KavitaSourceAlreadyExists() => l10n.kavitaDuplicateServer,
            CredentialStorageException() => l10n.credentialStorageUnavailable,
            _ => l10n.kavitaSaveFailed,
          };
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
          widget.source == null ? l10n.kavitaAddServer : l10n.mansouEditServer,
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
                  enabled: _loaded && !_saving,
                  autofocus: widget.source == null,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: l10n.mansouServerUrl,
                    hintText: 'https://kavita.example.com',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _token,
                  enabled: _loaded && !_saving,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(labelText: l10n.kavitaApiToken),
                ),
                const SizedBox(height: 12),
                Text(l10n.kavitaTokenHelp),
                const SizedBox(height: 12),
                TextField(
                  controller: _name,
                  enabled: _loaded && !_saving,
                  decoration: InputDecoration(labelText: l10n.sourceName),
                ),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (!_loaded && !_loading)
                  TextButton(onPressed: _load, child: Text(l10n.retry)),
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
            onPressed: _loaded && !_saving ? _save : null,
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }
}
