import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/smb/smb_source.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

bool get smbSupported =>
    !kIsWeb &&
    const {
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }.contains(defaultTargetPlatform);

String smbError(AppLocalizations l, Object error) => switch (error) {
  SmbFailure.credentials => l.smbCredentials,
  SmbFailure.changed => l.smbChanged,
  SmbFailure.duplicate => l.smbDuplicate,
  SmbFailure.space => l.smbSpace,
  SmbFailure.unavailable => l.smbUnavailable,
  MansouImportCancelled() => l.downloadCancelled,
  _ => l.smbImportFailed,
};

Future<void> showSmbEditor(BuildContext context, {LibrarySource? source}) =>
    showDialog<void>(context: context, builder: (_) => _Editor(source));

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.source);
  final LibrarySource? source;
  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final host = TextEditingController(text: widget.source?.endpoint?.host);
  late final share = TextEditingController(
    text: widget.source?.endpoint?.pathSegments.single,
  );
  late final name = TextEditingController(text: widget.source?.name);
  final user = TextEditingController();
  final password = TextEditingController();
  late bool signed = widget.source?.endpoint?.scheme == 'smb+signed';
  bool busy = false;
  String? error;
  @override
  void dispose() {
    for (final field in [name, host, share, user, password]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    final l = AppLocalizations.of(context);
    if (user.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = l.usernameAndPasswordRequired);
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final endpoint = smbEndpoint(
        host.text.trim(),
        share.text.trim(),
        signedOnly: signed,
      );
      await ref
          .read(smbSourcesProvider)
          .save(
            endpoint,
            SmbLogin(user.text.trim(), password.text),
            name.text,
            previous: widget.source,
          );
      ref.invalidate(librarySourcesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e is FormatException
              ? l.smbInvalid
              : e is SmbFailure
              ? smbError(l, e)
              : l.catalogSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget field(
      TextEditingController controller,
      String label, {
      bool fixed = false,
      bool secret = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        enabled: !busy && !fixed,
        obscureText: secret,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(labelText: label),
      ),
    );
    return PopScope(
      canPop: !busy,
      child: FbooksDialog(
        title: Text(l.smbShare),
        canClose: !busy,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            field(name, l.sourceName),
            field(host, l.smbHost, fixed: widget.source != null),
            field(share, l.smbShareName, fixed: widget.source != null),
            if (widget.source != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(l.smbReenter),
              ),
            field(user, l.username),
            field(password, l.password, secret: true),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: signed,
              onChanged: busy ? null : (v) => setState(() => signed = v),
              title: Text(l.smbLegacy),
              subtitle: Text(signed ? l.smbLegacyHelp : l.smbEncrypted),
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: Text(l.cancel),
          ),
          FilledButton(onPressed: busy ? null : save, child: Text(l.save)),
        ],
      ),
    );
  }
}

String _size(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1048576) return '${(bytes / 1024).toStringAsFixed(1)} KiB';
  return '${(bytes / 1048576).toStringAsFixed(2)} MiB';
}

class SmbSourcePage extends ConsumerStatefulWidget {
  const SmbSourcePage({
    super.key,
    required this.source,
    this.directory = const [],
    this.embedded = false,
  });
  final LibrarySource source;
  final List<String> directory;
  final bool embedded;
  @override
  ConsumerState<SmbSourcePage> createState() => _SmbPageState();
}

class _SmbPageState extends ConsumerState<SmbSourcePage> {
  final busy = <String>{};
  final ready = <String>{};
  MansouImportCancellation? request;
  late Future<List<SmbEntry>> rows;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    request?.isCancelled = true;
    final token = request = MansouImportCancellation();
    rows = ref
        .read(smbSourcesProvider)
        .browse(widget.source, widget.directory, token);
  }

  @override
  void dispose() {
    request?.isCancelled = true;
    super.dispose();
  }

  Future<void> download(SmbEntry entry) async {
    setState(() => busy.add(entry.path));
    final l = AppLocalizations.of(context);
    String message;
    try {
      await ref.read(trackedDownloadsProvider).smb(widget.source, entry);
      ready.add(entry.path);
      message = l.smbReady;
    } catch (e) {
      message = smbError(l, e);
    }
    if (!mounted) return;
    setState(() => busy.remove(entry.path));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: fbooksAppBar(
        showWindowControls: !widget.embedded,
        title: Text(
          widget.directory.lastOrNull ?? widget.source.name,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: MaterialLocalizations.of(context)
                .refreshIndicatorSemanticLabel,
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(load),
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<List<SmbEntry>>(
          future: rows,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(smbError(l, snapshot.error!)),
                      TextButton(
                        onPressed: () => setState(load),
                        child: Text(l.retry),
                      ),
                    ],
                  ),
                ),
              );
            }
            final entries = snapshot.requireData;
            if (entries.isEmpty) return Center(child: Text(l.smbEmpty));
            return ListView.builder(
              padding: EdgeInsets.symmetric(
                horizontal: pageHorizontalPadding(context),
              ),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final item = entries[index];
                final running = busy.contains(item.path);
                return ListTile(
                  leading: Icon(
                    item.directory
                        ? Icons.folder_outlined
                        : Icons.insert_drive_file_outlined,
                  ),
                  title: Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: item.directory
                      ? null
                      : Text(
                          ready.contains(item.path)
                              ? l.smbReady
                              : _size(item.size!),
                        ),
                  trailing: item.directory
                      ? const Icon(Icons.chevron_right)
                      : running
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Tooltip(
                          message: l.downloadToDevice,
                          child: const Icon(Icons.download_outlined),
                        ),
                  onTap: running
                      ? null
                      : () => item.directory
                            ? Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => SmbSourcePage(
                                    source: widget.source,
                                    directory: item.segments,
                                    embedded: widget.embedded,
                                  ),
                                ),
                              )
                            : download(item),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
