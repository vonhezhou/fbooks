import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/plugins/plugin_source_manager.dart';
import 'package:fbooks/application/plugins/source_plugin.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<LibrarySource?> showPluginSourceEditor(
  BuildContext context, {
  LibrarySource? source,
}) => showDialog<LibrarySource>(
  context: context,
  builder: (_) => _PluginEditor(source: source),
);

class _PluginEditor extends ConsumerStatefulWidget {
  const _PluginEditor({this.source});
  final LibrarySource? source;
  @override
  ConsumerState<_PluginEditor> createState() => _PluginEditorState();
}

class _PluginEditorState extends ConsumerState<_PluginEditor> {
  late final _definition = TextEditingController(
    text: widget.source?.pluginManifest,
  );
  late final _endpoint = TextEditingController(
    text: widget.source?.endpoint.toString(),
  );
  final _token = TextEditingController();
  late final _name = TextEditingController(text: widget.source?.name);
  bool _busy = false, _loaded = false, _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final source = widget.source;
      if (source != null) {
        _token.text =
            await ref
                .read(pluginTokenRepositoryProvider)
                .load(pluginCredentialKey(source)) ??
            '';
      }
      if (mounted) setState(() => _loaded = true);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = AppLocalizations.of(context)
                  .catalogCredentialsLoadFailed,
        );
      }
    }
  }

  @override
  void dispose() {
    _definition.dispose();
    _endpoint.dispose();
    _token.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withReadStream: true,
      );
      if (selection == null) return;
      final file = selection.files.single;
      if (file.size > 65536 || file.readStream == null) {
        throw const FormatException();
      }
      final bytes = <int>[];
      await for (final chunk in file.readStream!) {
        if (bytes.length + chunk.length > 65536) throw const FormatException();
        bytes.addAll(chunk);
      }
      final plugin = SourcePlugin.parse(utf8.decode(bytes));
      if (mounted) setState(() => _definition.text = plugin.json);
    } catch (_) {
      if (mounted) {
        setState(() => _error = AppLocalizations.of(context).pluginInvalid);
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _saving = false;
        });
      }
    }
  }

  Future<void> _save() async {
    if (_busy || !_loaded) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final l10n = AppLocalizations.of(context);
    try {
      final plugin = SourcePlugin.parse(_definition.text);
      plugin.endpoint(_endpoint.text);
      final approved = await showDialog<bool>(
        context: context,
        builder: (context) => FbooksDialog(
          title: Text(l10n.pluginPermissions),
          content: Text(
            '${plugin.name} · ${plugin.id} · v${plugin.version}\n\n${plugin.origins.join('\n')}\n\n${l10n.pluginPermissionHelp}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.save),
            ),
          ],
        ),
      );
      if (approved != true || !mounted) return;
      setState(() => _saving = true);
      final source = await ref
          .read(pluginSourceManagerProvider)
          .save(
            definition: plugin.json,
            endpoint: _endpoint.text,
            token: _token.text,
            previous: widget.source,
            name: _name.text,
          );
      ref.invalidate(librarySourcesProvider);
      if (mounted) Navigator.pop(context, source);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.pluginInvalid);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: FbooksDialog(
        title: Text(l10n.pluginSource),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextButton.icon(
                  onPressed: _busy ? null : _pick,
                  icon: const Icon(Icons.file_open_outlined),
                  label: Text(l10n.pluginImport),
                ),
                TextField(
                  key: const Key('plugin-definition'),
                  controller: _definition,
                  enabled: !_busy,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(labelText: l10n.pluginDefinition),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('plugin-endpoint'),
                  controller: _endpoint,
                  enabled: !_busy && widget.source == null,
                  decoration: InputDecoration(labelText: l10n.mansouServerUrl),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('plugin-token'),
                  controller: _token,
                  enabled: _loaded && !_busy,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(labelText: 'Bearer Token'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _name,
                  enabled: !_busy,
                  decoration: InputDecoration(labelText: l10n.sourceName),
                ),
                Text(l10n.pluginPermissionHelp),
                if (_error != null) Text(_error!),
                if (!_loaded)
                  TextButton(
                    onPressed: _busy ? null : _load,
                    child: Text(l10n.retry),
                  ),
                if (_saving) const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _busy || !_loaded ? null : _save,
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }
}
