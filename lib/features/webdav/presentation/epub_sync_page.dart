import 'package:fbooks/application/webdav/highlight_sync.dart';
import 'package:fbooks/application/webdav/bookmark_sync.dart';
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
    if (!canSyncProgress(publication)) return const SizedBox.shrink();
    return OutlinedButton.icon(
      icon: const Icon(Icons.sync),
      label: Text(
        publication.format == PublicationFormat.epub ||
                publication.format == PublicationFormat.text
            ? AppLocalizations.of(context).textSyncTitle
            : AppLocalizations.of(context).epubSyncTitle,
      ),
      onPressed: () async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => EpubSyncPage(
              publicationId: publication.id,
              format: SyncFormat.forBook(publication)!,
            ),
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
  const EpubSyncPage({
    super.key,
    required this.publicationId,
    required this.format,
  });
  final SyncFormat format;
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
  BookmarkPreview? _bookmarks;
  HighlightPreview? _highlights;
  SyncResource _mode = SyncResource.progress;
  ProgressFailure? _failure;
  bool _busy = false, _done = false;
  ProgressTarget? _verified;
  bool _automatic = false;
  bool _saved = false, _usingSaved = false, _storageError = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    _busy = true;
    try {
      final saved = await ref.read(progressProfileProvider).read();
      if (!mounted || saved == null) return;
      final target = saved.target;
      _automatic = saved.automatic.contains(widget.publicationId);
      _root.text = target.root.toString();
      _user.text = target.login.user;
      _password.text = target.login.password;
      _saved = _usingSaved = true;
    } catch (_) {
      _storageError = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleAutomatic(bool value) async {
    if (_busy || !_usingSaved) return;
    setState(() => _busy = true);
    try {
      final target = ProgressTarget(
        _root.text.trim(),
        RemoteFileLogin(_user.text.trim(), _password.text),
      );
      await ref
          .read(progressProfileProvider)
          .setAutomatic(widget.publicationId, target, value);
      _automatic = value;
      _storageError = false;
    } catch (_) {
      _storageError = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _updateProfile(ProgressTarget? target) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final profile = ref.read(progressProfileProvider);
      if (target == null) {
        await profile.forget();
        if (!mounted) return;
        if (_usingSaved) {
          _root.clear();
          _user.clear();
          _password.clear();
          _clear();
        }
      } else {
        await profile.save(target);
      }
      _automatic = false;
      _saved = _usingSaved = target != null;
      _storageError = false;
    } catch (_) {
      _storageError = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _cancel.isCancelled = true;
    _root.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clear() {
    _verified = null;
    _preview = null;
    _bookmarks = null;
    _highlights = null;
    _failure = null;
    _done = false;
  }

  Future<void> _run({
    ProgressAction? choice,
    bool recover = false,
    SyncResource mode = SyncResource.progress,
    HighlightChoice? colorChoice,
    bool merge = false,
  }) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final preview = _preview;
    final plan = _bookmarks;
    final highlights = _highlights;
    _mode = mode;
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
      if (mode == SyncResource.highlights) {
        final sync = ref.read(highlightSyncProvider);
        if (!merge) {
          _highlights = await sync.inspect(
            widget.publicationId,
            target,
            _cancel,
          );
          _verified = target;
        } else {
          await sync.merge(
            widget.publicationId,
            target,
            _cancel,
            highlights!,
            choice: colorChoice,
          );
          if (mounted) {
            ref.invalidate(readingAnnotationsProvider(widget.publicationId));
          }
          _done = true;
        }
        return;
      }
      if (mode == SyncResource.bookmarks) {
        final sync = ref.read(bookmarkSyncProvider);
        if (!merge) {
          _bookmarks = await sync.inspect(
            widget.publicationId,
            target,
            _cancel,
          );
          _verified = target;
        } else {
          final l = AppLocalizations.of(context);
          await sync.merge(
            widget.publicationId,
            target,
            _cancel,
            plan!,
            (point) => switch (point) {
              PageProgressPoint() => l.pageNumber(point.page),
              TextProgressPoint() => l.syncBookmarkName(
                point.chapter + 1,
                point.start,
              ),
            },
          );
          if (mounted) {
            ref.invalidate(readingBookmarksProvider(widget.publicationId));
          }
          _done = true;
        }
        return;
      }
      final sync = ref.read(epubProgressSyncProvider);
      if (choice == null) {
        _preview = await sync.inspect(
          widget.publicationId,
          target,
          _cancel,
          recover: recover,
        );
        _verified = target;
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
    final plan = _bookmarks;
    final highlights = _highlights;
    final canHighlight =
        widget.format == SyncFormat.epub || widget.format == SyncFormat.txt;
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
      onChanged: (_) => setState(() {
        // 地址或身份改变时不把已保存的密码带到新目标。
        if (_usingSaved && !secret) _password.clear();
        _usingSaved = false;
        _clear();
      }),
      decoration: InputDecoration(labelText: label),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(canHighlight ? l.textSyncTitle : l.epubSyncTitle),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SizedBox.expand(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l.epubSyncInfo),
                    if (canHighlight) Text(l.highlightPrivacy),
                    const SizedBox(height: 16),
                    field(_root, l.epubSyncRoot),
                    const SizedBox(height: 12),
                    field(_user, l.username),
                    const SizedBox(height: 12),
                    field(_password, l.password, secret: true),
                    if (_storageError) Text(l.epubSyncStorageError),
                    if (_usingSaved) ...[
                      Text(l.epubSyncSaved),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l.autoProgress),
                        subtitle: Text(l.autoProgressInfo),
                        value: _automatic,
                        onChanged: _busy ? null : _toggleAutomatic,
                      ),
                    ],
                    if (_saved || _storageError)
                      TextButton(
                        onPressed: _busy ? null : () => _updateProfile(null),
                        child: Text(l.epubSyncForget),
                      ),
                    if (!_usingSaved && _verified != null)
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _updateProfile(_verified),
                        child: Text(
                          _saved || _storageError
                              ? l.epubSyncReplace
                              : l.epubSyncSave,
                        ),
                      ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : () => _run(),
                      child: Text(l.epubSyncCompare),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _run(mode: SyncResource.bookmarks),
                      child: Text(l.syncCompareBookmarks),
                    ),
                    if (canHighlight)
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => _run(mode: SyncResource.highlights),
                        child: Text(l.compareHighlights),
                      ),
                    if (_busy) const LinearProgressIndicator(),
                    if (highlights != null) ...[
                      const SizedBox(height: 8),
                      Text(l.highlightSyncInfo),
                      if (highlights.upload == 0 &&
                          highlights.download == 0 &&
                          highlights.conflicts == 0)
                        Text(l.highlightsEqual)
                      else ...[
                        Text(
                          l.syncBookmarksCounts(
                            highlights.download,
                            highlights.upload,
                          ),
                        ),
                        if (highlights.conflicts > 0) ...[
                          Text(l.highlightConflicts(highlights.conflicts)),
                          for (final side in HighlightChoice.values)
                            OutlinedButton(
                              onPressed: _busy
                                  ? null
                                  : () => _run(
                                      mode: SyncResource.highlights,
                                      merge: true,
                                      colorChoice: side,
                                    ),
                              child: Text(
                                side == HighlightChoice.keepLocal
                                    ? l.mergeLocalColors
                                    : l.mergeRemoteColors,
                              ),
                            ),
                        ] else
                          FilledButton(
                            onPressed: _busy
                                ? null
                                : () => _run(
                                    mode: SyncResource.highlights,
                                    merge: true,
                                  ),
                            child: Text(l.mergeHighlights),
                          ),
                      ],
                    ],
                    if (plan != null) ...[
                      Text(l.syncBookmarksInfo),
                      if (plan.download == 0 && plan.upload == 0)
                        Text(l.syncBookmarksEqual)
                      else ...[
                        Text(l.syncBookmarksCounts(plan.download, plan.upload)),
                        FilledButton(
                          onPressed: _busy
                              ? null
                              : () => _run(
                                  mode: SyncResource.bookmarks,
                                  merge: true,
                                ),
                          child: Text(l.syncMergeBookmarks),
                        ),
                      ],
                    ],
                    if (_done)
                      Text(switch (_mode) {
                        SyncResource.progress => l.epubSyncDone,
                        SyncResource.bookmarks => l.syncBookmarksDone,
                        SyncResource.highlights => l.highlightsDone,
                      }),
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
                          ProgressFailure.changed =>
                            _mode == SyncResource.highlights
                                ? l.highlightsChanged
                                : l.epubSyncChanged,
                          ProgressFailure.busy => l.epubSyncBusy,
                          ProgressFailure.invalid ||
                          ProgressFailure.unsupported =>
                            _mode == SyncResource.highlights
                                ? l.highlightsInvalid
                                : l.epubSyncInvalid,
                          ProgressFailure.missing => l.epubSyncMissing,
                          ProgressFailure.unavailable => switch (_mode) {
                            SyncResource.progress => l.epubSyncFailed,
                            SyncResource.bookmarks => l.syncBookmarksFailed,
                            SyncResource.highlights => l.highlightsFailed,
                          },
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
                      ...progressPositions(l, preview),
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
                          onPressed: () =>
                              _run(choice: ProgressAction.download),
                          child: Text(l.epubSyncDownload),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String describeProgress(
  AppLocalizations l,
  ProgressPoint? point,
  int? percent,
) => point == null || percent == null
    ? l.epubSyncNone
    : switch (point) {
        PageProgressPoint() => l.pageNumber(point.page),
        TextProgressPoint() => l.epubSyncPosition(
          point.chapter + 1,
          percent,
          point.start,
        ),
      };

List<Widget> progressPositions(AppLocalizations l, ProgressPreview preview) => [
  ListTile(
    title: Text(l.epubSyncLocal),
    subtitle: Text(describeProgress(l, preview.local, preview.localPercent)),
  ),
  ListTile(
    title: Text(l.epubSyncRemote),
    subtitle: Text(
      describeProgress(l, preview.remote?.point, preview.remotePercent),
    ),
  ),
];
