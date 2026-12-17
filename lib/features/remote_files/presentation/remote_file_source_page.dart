import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/reader/presentation/reader_workspace_page.dart';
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

String fileSourceError(
  AppLocalizations l,
  Object error,
  LibrarySourceKind kind,
) => switch (error) {
  RemoteFileFailure.credentials => l.smbCredentials,
  RemoteFileFailure.changed => l.smbChanged,
  RemoteFileFailure.duplicate => l.smbDuplicate,
  RemoteFileFailure.space => l.smbSpace,
  RemoteFileFailure.unavailable =>
    kind == LibrarySourceKind.webdav ? l.davUnavailable : l.smbUnavailable,
  MansouImportCancelled() => l.downloadCancelled,
  _ => l.smbImportFailed,
};

Future<void> showFileSourceEditor(
  BuildContext context, {
  required LibrarySourceKind kind,
  LibrarySource? source,
}) => showDialog<void>(context: context, builder: (_) => _Editor(kind, source));

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.kind, this.source);
  final LibrarySourceKind kind;
  final LibrarySource? source;
  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  bool get dav => widget.kind == LibrarySourceKind.webdav;
  late final host = TextEditingController(
    text: dav
        ? widget.source?.endpoint?.toString()
        : widget.source?.endpoint?.host,
  );
  late final share = TextEditingController(
    text: dav ? null : widget.source?.endpoint?.pathSegments.single,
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
      final endpoint = dav
          ? webdavEndpoint(host.text.trim())
          : smbEndpoint(
              host.text.trim(),
              share.text.trim(),
              signedOnly: signed,
            );
      await ref
          .read(remoteFileSourcesProvider(widget.kind))
          .save(
            endpoint,
            RemoteFileLogin(user.text.trim(), password.text),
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
              ? (dav ? l.davInvalid : l.smbInvalid)
              : e is RemoteFileFailure
              ? fileSourceError(l, e, widget.kind)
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
        title: Text(dav ? "WebDAV" : l.smbShare),
        canClose: !busy,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            field(name, l.sourceName),
            field(
              host,
              dav ? l.davAddress : l.smbHost,
              fixed: widget.source != null,
            ),
            if (!dav)
              field(share, l.smbShareName, fixed: widget.source != null),
            if (widget.source != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(l.smbReenter),
              ),
            field(user, l.username),
            field(password, l.password, secret: true),
            if (dav)
              Text(l.davHelp)
            else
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

class RemoteFileSourcePage extends ConsumerStatefulWidget {
  const RemoteFileSourcePage({
    super.key,
    required this.source,
    this.directory = const [],
    this.embedded = false,
  });
  final LibrarySource source;
  final List<String> directory;
  final bool embedded;
  @override
  ConsumerState<RemoteFileSourcePage> createState() => _FilePageState();
}

class _FilePageState extends ConsumerState<RemoteFileSourcePage> {
  final _messages = GlobalKey<ScaffoldMessengerState>();
  final busy = <String>{};
  final opening = <String, MansouImportCancellation>{};
  final ready = <String>{};
  MansouImportCancellation? request;
  late Future<List<RemoteFileEntry>> rows;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    _messages.currentState?.removeCurrentSnackBar();
    _cancelRequests();
    final token = request = MansouImportCancellation();
    rows = ref
        .read(remoteFileSourcesProvider(widget.source.kind))
        .browse(widget.source, widget.directory, token);
  }

  void _cancelRequests() {
    request?.isCancelled = true;
    for (final token in opening.values) {
      token.isCancelled = true;
    }
    opening.clear();
  }

  @override
  void dispose() {
    _cancelRequests();
    super.dispose();
  }

  // 下载按钮绑定当前目录条目，不能把它排队留给下一版目录或阅读器。
  void _showMessage(SnackBar message) {
    _messages.currentState
      ?..removeCurrentSnackBar()
      ..showSnackBar(message);
  }

  Future<void> readOnline(RemoteFileEntry entry) async {
    _messages.currentState?.removeCurrentSnackBar();
    final token = MansouImportCancellation();
    setState(() => opening[entry.path] = token);
    final l = AppLocalizations.of(context);
    try {
      if (!entry.canStream(widget.source.kind)) {
        throw RemoteFileFailure.invalidFile;
      }
      final book = await ref
          .read(remoteComicReaderProvider(widget.source.kind))
          .prepare(widget.source, entry, token);
      if (mounted && !token.isCancelled) {
        await openReaderWorkspace(context, book);
      }
    } catch (error) {
      if (!mounted || token.isCancelled) return;
      final message =
          error is RemoteFileFailure && error != RemoteFileFailure.invalidFile
          ? fileSourceError(l, error, widget.source.kind)
          : l.remoteComicUnavailable;
      _showMessage(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: l.downloadToDevice,
            onPressed: () {
              if (mounted && !busy.contains(entry.path)) download(entry);
            },
          ),
        ),
      );
    } finally {
      if (mounted && opening[entry.path] == token) {
        setState(() => opening.remove(entry.path));
      }
    }
  }

  Future<void> download(RemoteFileEntry entry) async {
    _messages.currentState?.removeCurrentSnackBar();
    setState(() => busy.add(entry.path));
    final l = AppLocalizations.of(context);
    String message;
    try {
      await ref.read(trackedDownloadsProvider).remoteFile(widget.source, entry);
      ready.add(entry.path);
      message = l.smbReady;
    } catch (e) {
      message = fileSourceError(l, e, widget.source.kind);
    }
    if (!mounted) return;
    setState(() => busy.remove(entry.path));
    _showMessage(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) =>
      ScaffoldMessenger(key: _messages, child: _directory(context));

  Widget _directory(BuildContext context) {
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
        child: FutureBuilder<List<RemoteFileEntry>>(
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
                      Text(
                        fileSourceError(l, snapshot.error!, widget.source.kind),
                      ),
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
                final online = opening[item.path];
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
                      : online != null
                      ? IconButton(
                          tooltip: l.cancel,
                          icon: const Icon(Icons.cancel_outlined),
                          onPressed: () => online.isCancelled = true,
                        )
                      : running
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : item.name.toLowerCase().endsWith('.cbz')
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: l.onlineRead,
                              icon: const Icon(Icons.menu_book_outlined),
                              onPressed: () => readOnline(item),
                            ),
                            IconButton(
                              tooltip: l.downloadToDevice,
                              icon: const Icon(Icons.download_outlined),
                              onPressed: () => download(item),
                            ),
                          ],
                        )
                      : Tooltip(
                          message: l.downloadToDevice,
                          child: const Icon(Icons.download_outlined),
                        ),
                  onTap: running || online != null
                      ? null
                      : () => item.directory
                            ? Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => RemoteFileSourcePage(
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
