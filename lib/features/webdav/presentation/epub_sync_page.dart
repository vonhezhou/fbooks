import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class EpubSyncButton extends ConsumerWidget {
  const EpubSyncButton({super.key, required this.publication});
  final Publication publication;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!canSyncEpub(publication)) return const SizedBox.shrink();
    return OutlinedButton.icon(
      icon: const Icon(Icons.sync),
      label: Text(AppLocalizations.of(context).epubSyncTitle),
      onPressed: () async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => EpubSyncPage(publicationId: publication.id),
          ),
        );
        if (context.mounted) {
          ref.invalidate(readingProgressProvider(publication.id));
        }
      },
    );
  }
}

class EpubSyncPage extends ConsumerStatefulWidget {
  const EpubSyncPage({super.key, required this.publicationId});
  final String publicationId;
  @override
  ConsumerState<EpubSyncPage> createState() => _EpubSyncState();
}

class _EpubSyncState extends ConsumerState<EpubSyncPage> {
  final _root = TextEditingController();
  final _user = TextEditingController();
  final _password = TextEditingController();
  final _cancel = MansouImportCancellation();
  ProgressPreview? _preview;
  ProgressFailure? _failure;
  bool _busy = false, _done = false;

  @override
  void dispose() {
    _cancel.isCancelled = true;
    _root.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clear() {
    _preview = null;
    _failure = null;
    _done = false;
  }

  Future<void> _run({ProgressAction? choice, bool recover = false}) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final preview = _preview;
    setState(() {
      _busy = true;
      _clear();
    });
    try {
      if (_user.text.trim().isEmpty || _password.text.isEmpty) {
        throw ProgressFailure.credentials;
      }
      final target = ProgressTarget(
        _root.text.trim(),
        RemoteFileLogin(_user.text.trim(), _password.text),
      );
      final sync = ref.read(epubProgressSyncProvider);
      if (choice == null) {
        _preview = await sync.inspect(
          widget.publicationId,
          target,
          _cancel,
          recover: recover,
        );
      } else {
        await sync.apply(
          widget.publicationId,
          target,
          _cancel,
          preview!,
          choice,
        );
        _done = true;
      }
    } on FormatException {
      _failure = ProgressFailure.directory;
    } on ProgressFailure catch (error) {
      _failure = error;
    } on Exception {
      _failure = ProgressFailure.unavailable;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final preview = _preview;
    final failure = _failure;
    Widget field(
      TextEditingController controller,
      String label, {
      bool secret = false,
    }) => TextField(
      controller: controller,
      enabled: !_busy,
      autocorrect: false,
      enableSuggestions: false,
      obscureText: secret,
      onChanged: (_) => setState(_clear),
      decoration: InputDecoration(labelText: label),
    );
    String describe(ProgressPoint? point, int? percent) =>
        point == null || percent == null
        ? l.epubSyncNone
        : l.epubSyncPosition(point.chapter + 1, percent, point.start);
    return Scaffold(
      appBar: AppBar(title: Text(l.epubSyncTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(l.epubSyncInfo),
                const SizedBox(height: 16),
                field(_root, l.epubSyncRoot),
                const SizedBox(height: 12),
                field(_user, l.username),
                const SizedBox(height: 12),
                field(_password, l.password, secret: true),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : () => _run(),
                  child: Text(l.epubSyncCompare),
                ),
                const SizedBox(height: 16),
                if (_busy) const LinearProgressIndicator(),
                if (_done) Text(l.epubSyncDone),
                if (failure != null)
                  Text(
                    switch (failure) {
                      ProgressFailure.directory => l.epubSyncDir,
                      ProgressFailure.credentials => l.epubSyncAuth,
                      ProgressFailure.secureConnection =>
                        l.epubSyncSecureConnection,
                      ProgressFailure.corruptBaseline => l.epubSyncCorrupt,
                      ProgressFailure.baseline => l.epubSyncBaseline,
                      ProgressFailure.network => l.epubSyncNetwork,
                      ProgressFailure.changed => l.epubSyncChanged,
                      ProgressFailure.busy => l.epubSyncBusy,
                      ProgressFailure.invalid ||
                      ProgressFailure.unsupported => l.epubSyncInvalid,
                      ProgressFailure.missing => l.epubSyncMissing,
                      ProgressFailure.unavailable => l.epubSyncFailed,
                    },
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (failure == ProgressFailure.corruptBaseline)
                  OutlinedButton(
                    onPressed: () => _run(recover: true),
                    child: Text(l.epubSyncRecover),
                  ),
                if (preview != null) ...[
                  ListTile(
                    title: Text(l.epubSyncLocal),
                    subtitle: Text(
                      describe(preview.local, preview.localPercent),
                    ),
                  ),
                  ListTile(
                    title: Text(l.epubSyncRemote),
                    subtitle: Text(
                      describe(preview.remote?.point, preview.remotePercent),
                    ),
                  ),
                  if (preview.action == ProgressAction.equal)
                    Text(l.epubSyncEqual),
                  if (preview.action == ProgressAction.conflict)
                    Text(l.epubSyncConflict),
                  if (preview.action == ProgressAction.upload ||
                      preview.action == ProgressAction.conflict)
                    OutlinedButton(
                      onPressed: () => _run(choice: ProgressAction.upload),
                      child: Text(l.epubSyncUpload),
                    ),
                  if (preview.action == ProgressAction.download ||
                      preview.action == ProgressAction.conflict)
                    OutlinedButton(
                      onPressed: () => _run(choice: ProgressAction.download),
                      child: Text(l.epubSyncDownload),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
