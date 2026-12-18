import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/backup/remote_backup.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RemoteBackupDialog extends ConsumerStatefulWidget {
  const RemoteBackupDialog({super.key});

  @override
  ConsumerState<RemoteBackupDialog> createState() => _RemoteBackupDialogState();
}

class _RemoteBackupDialogState extends ConsumerState<RemoteBackupDialog> {
  final _root = TextEditingController();
  final _user = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController(text: _newName());
  final _pass = TextEditingController();
  final _repeat = TextEditingController();
  bool _upload = true, _busy = false, _done = false;
  String? _error;

  static String _newName() {
    final stamp = DateTime.now().toUtc().toIso8601String().split('.').first;
    return "${stamp.replaceAll(':', '-')}Z";
  }

  @override
  void dispose() {
    for (final c in [_root, _user, _password, _name, _pass, _repeat]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run() async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_upload && _pass.text != _repeat.text) {
        _error = l.remoteBackupMismatch;
        return;
      }
      if (_user.text.trim().isEmpty ||
          _password.text.isEmpty ||
          _pass.text.trim().runes.length < 12) {
        throw BackupFailure.input;
      }
      final target = BackupTarget(
        _root.text.trim(),
        RemoteFileLogin(_user.text.trim(), _password.text),
        _name.text.trim(),
      );
      final service = ref.read(remoteBackupProvider);
      if (_upload) {
        await service.upload(target, _pass.text);
        if (mounted) {
          _done = true;
          _pass.clear();
          _repeat.clear();
          _password.clear();
        }
      } else {
        final plan = await service.preview(target, _pass.text);
        if (!mounted) {
          await service.library.discardPlan(plan.id);
          return;
        }
        Navigator.of(context).pop(plan);
      }
    } on BackupFailure catch (e) {
      _error = switch (e) {
        BackupFailure.input => l.remoteBackupInput,
        BackupFailure.directory => l.remoteBackupDirectory,
        BackupFailure.credentials => l.epubSyncAuth,
        BackupFailure.exists => l.remoteBackupExists,
        BackupFailure.missing => l.remoteBackupMissing,
        BackupFailure.tooLarge => l.remoteBackupLimit,
        BackupFailure.invalid => l.remoteBackupInvalid,
        BackupFailure.unavailable => l.remoteBackupFailed,
        BackupFailure.unconfirmed => l.remoteBackupPending,
      };
    } on FormatException {
      _error = l.remoteBackupDirectory;
    } catch (_) {
      _error = l.remoteBackupFailed;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget field(
      TextEditingController c,
      String label, {
      bool secret = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: TextField(
        controller: c,
        enabled: !_busy,
        obscureText: secret,
        autocorrect: false,
        enableSuggestions: false,
        onChanged: (_) {
          if (c == _root || c == _user) _password.clear();
          if (_error != null) setState(() => _error = null);
        },
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
    return PopScope(
      canPop: !_busy,
      child: FbooksDialog(
        canClose: !_busy,
        title: Text(l.remoteBackup),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_done) ...[
              Text(l.remoteBackupVerified),
              const SizedBox(height: 12),
              SelectableText(
                _name.text.trim(),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Text(l.remoteBackupSecret),
            ] else ...[
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: true, label: Text(l.remoteBackupUpload)),
                  ButtonSegment(
                    value: false,
                    label: Text(l.remoteBackupPreview),
                  ),
                ],
                selected: {_upload},
                onSelectionChanged: _busy
                    ? null
                    : (selection) => setState(() {
                        if (_upload == selection.single) return;
                        _upload = selection.single;
                        if (_error == null) {
                          _name.text = _upload ? _newName() : '';
                        }
                        _error = null;
                        _repeat.clear();
                      }),
              ),
              const SizedBox(height: 12),
              Text(_upload ? l.remoteBackupInfo : l.backupMergePolicy),
              const SizedBox(height: 6),
              Text(l.remoteBackupSecret),
              field(_root, l.remoteBackupRoot),
              field(_user, l.username),
              field(_password, l.remoteBackupPassword, secret: true),
              field(_name, l.remoteBackupId),
              field(_pass, l.remoteBackupPassphrase, secret: true),
              if (_upload) field(_repeat, l.remoteBackupRepeat, secret: true),
              const SizedBox(height: 14),
              if (_error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_busy) ...[
                const LinearProgressIndicator(),
                Text(_upload ? l.remoteBackupSending : l.remoteBackupReceiving),
              ] else
                FilledButton(
                  key: const Key('remote-backup-run'),
                  onPressed: _run,
                  child: Text(
                    _upload ? l.remoteBackupUpload : l.remoteBackupPreview,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
