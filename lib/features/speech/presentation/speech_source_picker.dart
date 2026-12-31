import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/domain/speech/mimo_api_key_store.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SpeechSourcePicker extends ConsumerWidget {
  const SpeechSourcePicker({super.key, required this.controller});

  final SpeechController controller;

  Future<void> _select(
    BuildContext context,
    WidgetRef ref,
    SpeechSource source,
  ) async {
    final l = AppLocalizations.of(context);
    if (source != SpeechSource.system) {
      // 进入 MiMo 设置前不查询安全存储。保存密钥与本次授权是两个独立动作。
      final store = source == SpeechSource.mimo
          ? ref.read(mimoApiKeyStoreProvider)
          : null;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => store != null
            ? _MimoDialog(controller: controller, store: store)
            : FbooksDialog(
                title: Text(l.speechEdgeConfirm),
                content: Text(l.speechEdgePrivacy),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l.cancel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l.speechEnable),
                  ),
                ],
              ),
      );
      if (!context.mounted || accepted != true) return;
    }
    await controller.setSource(source);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final source in SpeechSource.values)
            if (controller.hasSource(source))
              ChoiceChip(
                key: Key('speech-${source.name}'),
                selected: controller.source == source,
                showCheckmark: false,
                label: Text(switch (source) {
                  SpeechSource.system => l.speechSystem,
                  SpeechSource.edge => l.speechEdgeName,
                  SpeechSource.mimo => l.speechMimo,
                }),
                tooltip: switch (source) {
                  SpeechSource.system =>
                    controller.online ? l.speechOffline : l.speechVoice,
                  SpeechSource.edge => l.speechEdge,
                  SpeechSource.mimo => null,
                },
                onSelected: (selected) {
                  if (selected || source == SpeechSource.mimo) {
                    _select(context, ref, source);
                  }
                },
              ),
          if (controller.source == SpeechSource.mimo)
            IconButton(
              tooltip: l.speechMimoKey,
              onPressed: () => _select(context, ref, SpeechSource.mimo),
              icon: const Icon(Icons.key_outlined),
            ),
        ],
      ),
    );
  }
}

enum _KeyStep { loading, loadFailed, edit, ready, delete }

class _MimoDialog extends StatefulWidget {
  const _MimoDialog({required this.controller, required this.store});
  final SpeechController controller;
  final MimoApiKeyStore store;

  @override
  State<_MimoDialog> createState() => _MimoDialogState();
}

class _MimoDialogState extends State<_MimoDialog> {
  final _key = TextEditingController();
  _KeyStep _step = _KeyStep.loading;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final exists = await widget.store.hasKey();
      if (!mounted) return;
      setState(() => _step = exists ? _KeyStep.ready : _KeyStep.edit);
    } catch (_) {
      if (mounted) setState(() => _step = _KeyStep.loadFailed);
    }
  }

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _changeKey() async {
    if (_saving) return;
    final deleting = _step == _KeyStep.delete;
    final value = _key.text.trim();
    if (!deleting && value.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final controller = widget.controller;
      if (controller.source == SpeechSource.mimo) {
        await controller.setSource(SpeechSource.system);
        if (!mounted) return;
        if (controller.source != SpeechSource.system) {
          throw StateError('MiMo still active');
        }
      }
      if (deleting) {
        await widget.store.clear();
        if (mounted) Navigator.pop(context);
        return;
      }
      await widget.store.save(value);
      if (!mounted) return;
      _key.clear();
      setState(() {
        _step = _KeyStep.ready;
        _saving = false;
      });
    } catch (error) {
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      setState(() {
        _error = switch (error) {
          FormatException() => l.speechMimoKeyInvalid,
          _ when widget.controller.source == SpeechSource.mimo =>
            l.speechMimoError,
          _ => l.credentialStorageUnavailable,
        };
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final active = widget.controller.source == SpeechSource.mimo;
    final deleting = _step == _KeyStep.delete;
    final editing = _step == _KeyStep.edit;
    return PopScope(
      canPop: !_saving,
      child: FbooksDialog(
        title: Text(active || deleting ? l.speechMimoKey : l.speechMimoConfirm),
        canClose: !_saving,
        destructive: deleting,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_step == _KeyStep.loading || _saving)
              const LinearProgressIndicator(),
            if (editing) ...[
              TextField(
                controller: _key,
                enabled: !_saving,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: l.speechMimoKey),
              ),
              const SizedBox(height: 12),
            ],
            if (deleting) Text(l.speechMimoKeyDelete),
            if (active)
              Text(l.speechMimoKeyChange)
            else if (!deleting)
              Text(l.speechMimoPrivacy),
            if (_step == _KeyStep.ready) ...[
              const SizedBox(height: 12),
              Text(l.speechMimoKeySaved),
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => setState(() => _step = _KeyStep.edit),
                    child: Text(l.edit),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _step = _KeyStep.delete),
                    child: Text(l.delete),
                  ),
                ],
              ),
            ],
            if (_error != null || _step == _KeyStep.loadFailed)
              Text(
                _error ?? l.credentialStorageUnavailable,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(active && _step == _KeyStep.ready ? l.close : l.cancel),
          ),
          if (_step == _KeyStep.loadFailed)
            FilledButton(
              onPressed: () {
                setState(() => _step = _KeyStep.loading);
                _load();
              },
              child: Text(l.retry),
            )
          else if (editing || deleting)
            FilledButton(
              onPressed: _saving || (editing && _key.text.trim().isEmpty)
                  ? null
                  : _changeKey,
              child: Text(deleting ? l.delete : l.save),
            )
          else if (_step == _KeyStep.ready && !active)
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.speechEnable),
            ),
        ],
      ),
    );
  }
}
