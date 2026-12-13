import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_source_settings.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MansouSourceSettingsPage extends ConsumerStatefulWidget {
  const MansouSourceSettingsPage({
    super.key,
    required this.server,
    required this.source,
  });
  final LibrarySource server;
  final MansouManagedSource source;
  @override
  ConsumerState<MansouSourceSettingsPage> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<MansouSourceSettingsPage> {
  final _form = GlobalKey<FormState>();
  final _inputs = <String, TextEditingController>{};
  final _visible = <String>{};
  final _draft = <String, Object?>{};
  final _dirty = <String>{};
  final _messages = <String>[];
  MansouSourceSettings? _settings;
  MansouImportCancellation? _request;
  bool _busy = false;
  bool _dialogOpen = false;
  Object? _error;
  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void dispose() {
    _request?.isCancelled = true;
    for (final controller in _inputs.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _adopt(MansouSourceSettings next, {bool discard = false}) {
    final unsaved = {
      if (!discard)
        for (final key in _dirty) key: _draft[key],
    };
    _settings = next;
    _draft.clear();
    _dirty.clear();
    for (final field in next.fields) {
      if (field.kind == MansouSettingKind.callback) continue;
      final saved = next.values.containsKey(field.key)
          ? next.values[field.key]
          : field.defaultValue;
      final value = unsaved.containsKey(field.key) ? unsaved[field.key] : saved;
      _draft[field.key] = value;
      if (!mansouSettingValueEquals(value, saved)) _dirty.add(field.key);
      if (field.kind == MansouSettingKind.input) {
        _inputs.putIfAbsent(field.key, TextEditingController.new).text =
            value?.toString() ?? '';
      }
    }
  }

  void _change(String key, Object? value) {
    setState(() {
      _draft[key] = value;
      _dirty.add(key);
    });
  }

  Future<void> _read() async {
    if (_busy) return;
    await _run(
      (client, request) =>
          client.read(widget.server, widget.source.key, request),
    );
  }

  Future<void> _run(
    Future<MansouSourceSettings> Function(
      MansouSourceSettingsClient,
      MansouImportCancellation,
    )
    operation, {
    bool discard = false,
  }) async {
    if (_busy) return;
    final client = ref.read(mansouSourceSettingsClientProvider),
        request = _request = MansouImportCancellation();
    setState(() {
      _busy = true;
      _error = null;
      _messages.clear();
    });
    try {
      var result = await operation(client, request);
      request.check();
      if (!mounted) return;
      setState(() => _adopt(result, discard: discard));
      final events = [...result.events];
      var handled = 0;
      while (events.isNotEmpty) {
        if (++handled > 100) {
          throw const FormatException('Too many setting events');
        }
        request.check();
        if (!mounted) return;
        final event = events.removeAt(0);
        if (event is MansouSettingMessage) {
          setState(() => _messages.add(event.message));
          continue;
        }
        final dialog = event as MansouSettingDialog;
        final l10n = AppLocalizations.of(context);
        // 正等待用户确认时不展示后台请求进度，保留操作锁。
        setState(() => _dialogOpen = true);
        final choice = await showDialog<int>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(dialog.title),
            content: Text(dialog.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
              for (var i = 0; i < dialog.buttons.length; i++)
                TextButton(
                  onPressed: () => Navigator.pop(context, i),
                  child: Text(dialog.buttons[i]),
                ),
            ],
          ),
        );
        request.check();
        if (!mounted) return;
        setState(() => _dialogOpen = false);
        result = await client.respond(
          widget.server,
          widget.source.key,
          dialog.id,
          choice,
          request,
        );
        request.check();
        if (!mounted) return;
        setState(() => _adopt(result));
        events.addAll(result.events);
      }
      ref.invalidate(catalogRemoteSourcesProvider(widget.server));
    } on MansouImportCancelled {
      // 取消后的操作结果可能未知，不自动重发回调或保存。
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _dialogOpen = false;
        });
      }
    }
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final values = {for (final key in _dirty) key: _draft[key]};
    await _run(
      (client, request) =>
          client.save(widget.server, widget.source.key, values, request),
      discard: true,
    );
  }

  Future<void> _reset() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.mansouResetSettings),
        content: Text(l10n.mansouAccountShared),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.mansouResetSettings),
          ),
        ],
      ),
    );
    if (yes != true || !mounted || _busy) return;
    await _run(
      (client, request) =>
          client.reset(widget.server, widget.source.key, request),
      discard: true,
    );
  }

  Widget _field(MansouSettingField field, AppLocalizations l10n) {
    final value = _draft[field.key];
    switch (field.kind) {
      case MansouSettingKind.callback:
        return ListTile(
          title: Text(field.title),
          trailing: TextButton(
            key: ValueKey(('setting-action', field.key)),
            onPressed: _busy
                ? null
                : () => _run(
                    (client, request) => client.invoke(
                      widget.server,
                      widget.source.key,
                      field.key,
                      request,
                    ),
                  ),
            child: Text(field.buttonText ?? l10n.mansouRunSetting),
          ),
        );
      case MansouSettingKind.toggle:
        return SwitchListTile(
          key: ValueKey(('setting-switch', field.key)),
          title: Text(field.title),
          value: value == true,
          onChanged: _busy ? null : (v) => _change(field.key, v),
        );
      case MansouSettingKind.select:
        final selected = field.options.indexWhere(
          (o) => mansouSettingValueEquals(o.value, value),
        );
        return DropdownButtonFormField<int>(
          key: ValueKey(('setting-select', field.key, selected)),
          initialValue: selected < 0 ? null : selected,
          isExpanded: true,
          decoration: InputDecoration(labelText: field.title),
          items: [
            for (var i = 0; i < field.options.length; i++)
              DropdownMenuItem(value: i, child: Text(field.options[i].label)),
          ],
          onChanged: _busy
              ? null
              : (i) {
                  if (i != null) _change(field.key, field.options[i].value);
                },
        );
      case MansouSettingKind.input:
        final numeric = field.defaultValue is num;
        return TextFormField(
          key: ValueKey(('setting-input', field.key)),
          controller: _inputs[field.key],
          enabled: !_busy,
          obscureText: !_visible.contains(field.key),
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          autofillHints: const [],
          decoration: InputDecoration(
            labelText: field.title,
            suffixIcon: IconButton(
              onPressed: () => setState(() {
                if (!_visible.remove(field.key)) _visible.add(field.key);
              }),
              icon: Icon(
                _visible.contains(field.key)
                    ? Icons.visibility_off
                    : Icons.visibility,
              ),
            ),
          ),
          onChanged: (text) =>
              _change(field.key, numeric ? num.tryParse(text) : text),
          validator: (text) =>
              numeric && (num.tryParse(text ?? '')?.isFinite != true)
              ? l10n.mansouInvalidOperation
              : null,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), settings = _settings;
    final error = _error;
    return Scaffold(
      appBar: fbooksAppBar(
        title: Text(l10n.mansouSourceSettings),
        actions: [
          IconButton(
            tooltip: l10n.retry,
            onPressed: _busy ? null : _read,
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
              if (_busy && !_dialogOpen) const LinearProgressIndicator(),
              if (error != null && settings == null)
                Text(switch (error) {
                  MansouRequestException(statusCode: 401) =>
                    l10n.mansouAuthenticationFailed,
                  MansouRequestException(code: 'SOURCE_SETTINGS_INVALID') =>
                    l10n.mansouSettingsInvalid,
                  MansouRequestException(code: 'SOURCE_INTERACTION_EXPIRED') =>
                    l10n.mansouSettingExpired,
                  _ => l10n.mansouMutationUnknown,
                }, key: const ValueKey('settings-error')),
              if (settings == null && !_busy)
                TextButton(onPressed: _read, child: Text(l10n.retry)),
              if (settings != null)
                Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (settings.fields.isEmpty) Text(l10n.mansouNoSettings),
                      for (final field in settings.fields)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: _field(field, l10n),
                        ),
                      for (final message in _messages) Text(message),
                      if (error != null)
                        Text(switch (error) {
                          MansouRequestException(statusCode: 401) =>
                            l10n.mansouAuthenticationFailed,
                          MansouRequestException(
                            code: 'SOURCE_SETTINGS_INVALID',
                          ) =>
                            l10n.mansouSettingsInvalid,
                          MansouRequestException(
                            code: 'SOURCE_INTERACTION_EXPIRED',
                          ) =>
                            l10n.mansouSettingExpired,
                          _ => l10n.mansouMutationUnknown,
                        }, key: const ValueKey('settings-error')),
                      FilledButton(
                        key: const ValueKey('settings-save'),
                        onPressed: _busy || _dirty.isEmpty ? null : _save,
                        child: Text(l10n.save),
                      ),
                      TextButton(
                        onPressed: _busy ? null : _reset,
                        child: Text(l10n.mansouResetSettings),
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
