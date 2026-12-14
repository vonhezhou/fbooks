import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/reader/presentation/reader_workspace_page.dart';

import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/opds/opds_acquisition_importer.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:fbooks/features/library/presentation/publication_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Publication catalogPublication(CatalogBook book) => Publication(
  id: book.identity.toString(),
  source: book.source,
  title: book.title,
  authors: book.authors,
  format: book.format,
  coverUri: book.cover,
  description: book.description,
);

class CatalogBookTile extends StatelessWidget {
  const CatalogBookTile({super.key, required this.book});
  final CatalogBook book;
  @override
  Widget build(BuildContext context) => ListTile(
    leading: PublicationCover(
      publication: catalogPublication(book),
      width: 40,
      height: 56,
    ),
    title: Text(book.title),
    subtitle: Text(book.authors.join(', ')),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => CatalogBookDetailsPage(book: book),
      ),
    ),
  );
}

class CatalogBookDetailsPage extends ConsumerStatefulWidget {
  const CatalogBookDetailsPage({super.key, required this.book});
  final CatalogBook book;
  @override
  ConsumerState<CatalogBookDetailsPage> createState() =>
      _CatalogBookDetailsPageState();
}

class _CatalogBookDetailsPageState
    extends ConsumerState<CatalogBookDetailsPage> {
  final _request = MansouImportCancellation();
  MansouImportCancellation? _transfer;
  OpdsDownloadCancellation? _opdsTransfer;
  late Future<CatalogBook> _details;
  MansouDownload? _task;
  CatalogDownloadStatus? _status;
  Timer? _poll;
  bool _polling = false;
  bool _pollAgain = false;
  int _taskVersion = 0;
  bool _busy = false;
  String? _error;
  double? _fraction;

  @override
  void initState() {
    super.initState();
    _load();
    if (![
      LibrarySourceKind.kavita,
      LibrarySourceKind.plugin,
    ].contains(widget.book.source.kind)) {
      unawaited(_restoreTask());
    }
  }

  void _load() {
    _details = ref.read(sourceCatalogProvider).details(widget.book, _request);
  }

  Future<void> _restoreTask() async {
    final version = _taskVersion;
    try {
      final publication = await ref
          .read(publicationRepositoryProvider)
          .findByAssetLocation(widget.book.identity);
      final identity = publication?.assets
          .where((asset) => asset.kind == PublicationAssetKind.remoteDownload)
          .firstOrNull
          ?.location;
      if (!mounted || identity == null || version != _taskVersion) return;
      setState(
        () => _task = MansouDownload(
          id: identity.pathSegments.last,
          title: widget.book.title,
          kind: widget.book.isComic
              ? MansouDownloadKind.comic
              : MansouDownloadKind.novel,
          authors: widget.book.authors,
        ),
      );
      await _refreshTask();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = AppLocalizations.of(context).sourceSearchFailed,
        );
      }
    }
  }

  @override
  void dispose() {
    _request.isCancelled = true;
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refreshTask() async {
    if (!mounted || _task == null) return;
    if (_polling) {
      _pollAgain = true;
      return;
    }
    _poll?.cancel();
    if (ModalRoute.of(context)?.isCurrent == false) {
      _poll = Timer(const Duration(seconds: 2), _refreshTask);
      return;
    }
    _polling = true;
    final version = _taskVersion;
    try {
      final status = await ref
          .read(sourceCatalogProvider)
          .downloadStatus(widget.book, _task!);
      if (!mounted || version != _taskVersion) return;
      setState(() {
        _status = status;
        _error = null;
      });
      if (['queued', 'running'].contains(status.status)) {
        _poll = Timer(const Duration(seconds: 2), _refreshTask);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = AppLocalizations.of(context).sourceSearchFailed,
        );
      }
    } finally {
      _polling = false;
      if (_pollAgain && mounted) {
        _pollAgain = false;
        unawaited(_refreshTask());
      }
    }
  }

  Future<Publication> _add(CatalogBook book) async {
    final publication = await ref.read(catalogLibraryProvider).add(book);
    return publication;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on MansouImportCancelled {
      /* 取消保留书库元数据与服务器任务。 */
    } on KavitaRequestException catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(
          () => _error = error.statusCode == 401
              ? l10n.kavitaAuthenticationFailed
              : error.statusCode == 403
              ? l10n.kavitaDownloadDenied
              : l10n.sourceSearchFailed,
        );
      }
    } on KavitaOriginalChanged {
      if (mounted) {
        setState(
          () => _error = AppLocalizations.of(context).kavitaOriginalChanged,
        );
      }
    } on OpdsDownloadCancelled {
      /* 取消后可重试传输。 */
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = AppLocalizations.of(context).sourceSearchFailed,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _transfer = null;
          _opdsTransfer = null;
        });
      }
    }
  }

  Future<void> _read(CatalogBook book, {CatalogChapter? chapter}) async {
    final publication = await _add(book);
    if (!mounted) return;
    if (chapter != null) {
      final index = book.chapters.indexWhere((item) => item.key == chapter.key);
      await ref
          .read(readingProgressRepositoryProvider)
          .save(
            ReadingProgress(
              publicationId: publication.id,
              locator: book.isComic
                  ? ComicPageLocator(0, chapterId: chapter.key)
                  : TextOffsetLocator(
                      chapterIndex: index,
                      offset: 0,
                      chapterId: chapter.key,
                    ),
              updatedAt: DateTime.now(),
            ),
          );
    }
    ref.invalidate(readingProgressProvider(publication.id));
    ref.invalidate(comicReaderSessionProvider(publication.id));
    ref.invalidate(flowReadingSessionProvider(publication.id));
    if (!mounted) return;
    await openReaderWorkspace(context, publication);
  }

  Future<void> _kavita(CatalogBook book, {bool read = false}) async {
    final cancellation = MansouImportCancellation();
    _transfer = cancellation;
    final publication = await ref
        .read(trackedDownloadsProvider)
        .kavita(
          book,
          cancellation,
          onProgress: (value) {
            if (mounted) setState(() => _fraction = value);
          },
        );
    _invalidateFile(publication);
    if (read && mounted && !cancellation.isCancelled) {
      await openReaderWorkspace(context, publication);
    }
  }

  Future<void> _download(CatalogBook book) async {
    if (book.source.kind == LibrarySourceKind.plugin) {
      final token = _transfer = MansouImportCancellation();
      final publication = await ref
          .read(trackedDownloadsProvider)
          .plugin(
            book,
            token,
            onProgress: (value) {
              if (mounted) setState(() => _fraction = value);
            },
          );
      _invalidateFile(publication);
      return;
    }
    if (book.source.kind == LibrarySourceKind.kavita) {
      await _kavita(book);
      return;
    }
    if (book.source.kind == LibrarySourceKind.audiobookshelf) {
      final cancellation = MansouImportCancellation();
      _transfer = cancellation;
      final publication = await ref
          .read(trackedDownloadsProvider)
          .audio(
            book,
            cancellation,
            onProgress: (fraction) {
              if (mounted) setState(() => _fraction = fraction);
            },
          );
      _invalidateFile(publication);
      return;
    }
    if (book.canReadOnline) {
      _taskVersion++;
      final task = await ref.read(sourceCatalogProvider).download(book);
      await ref.read(catalogLibraryProvider).attachDownload(book, task);
      if (!mounted) return;
      setState(() => _task = task);
      await _refreshTask();
      return;
    }
    final cancellation = OpdsDownloadCancellation();
    _opdsTransfer = cancellation;
    final publication = await ref
        .read(trackedDownloadsProvider)
        .opds(
          source: book.source,
          publication: book.opdsPublication,
          acquisition: book.acquisitions.first,
          cancellation: cancellation,
          onProgress: (progress) {
            if (mounted) setState(() => _fraction = progress.fraction);
          },
        );
    _invalidateFile(publication);
  }

  Future<void> _taskAction(String action) async {
    _taskVersion++;
    _poll?.cancel();
    await ref
        .read(sourceCatalogProvider)
        .controlDownload(widget.book, _task!, action);
    await _refreshTask();
  }

  Future<void> _import() async {
    final cancellation = MansouImportCancellation();
    _transfer = cancellation;
    final publication = await ref
        .read(trackedDownloadsProvider)
        .mansou(
          source: widget.book.source,
          download: _task!,
          format: widget.book.isComic
              ? PublicationFormat.comicArchive
              : PublicationFormat.epub,
          cancellation: cancellation,
          onProgress: (fraction) {
            if (mounted) setState(() => _fraction = fraction);
          },
        );
    _invalidateFile(publication);
  }

  void _invalidateFile(Publication publication) {
    if (!mounted) return;
    ref.invalidate(publicationContentInfoProvider(publication.id));
    ref.invalidate(comicReaderSessionProvider(publication.id));
    ref.invalidate(flowReadingSessionProvider(publication.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final publication = ref
        .watch(libraryPublicationsProvider)
        .asData
        ?.value
        .where(
          (item) => item.assets.any(
            (asset) =>
                asset.location == widget.book.identity ||
                // 直接 OPDS 获取只保存文件 URL，匹配范围仍限定在原书源。
                (item.source.id == widget.book.source.id &&
                    widget.book.acquisitions.any(
                      (acquisition) => acquisition.href == asset.location,
                    )),
          ),
        )
        .firstOrNull;
    final downloaded =
        publication?.assets.any((asset) => asset.kind.isReadableLocalFile) ==
        true;
    return Scaffold(
      appBar: fbooksAppBar(title: Text(l10n.publicationDetails)),
      body: FutureBuilder<CatalogBook>(
        future: _details,
        builder: (context, snapshot) {
          final book = snapshot.data ?? widget.book;
          final horizontalPadding = MediaQuery.sizeOf(context).width > 960
              ? 64.0
              : 24.0;
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: 24,
                ),
                sliver: SliverList.list(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PublicationCover(
                          publication: catalogPublication(book),
                          width: 96,
                          height: 144,
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                [
                                  book.pageStream?.progressIcon,
                                  book.title,
                                ].whereType<String>().join(' '),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              const SizedBox(height: 8),
                              Text(book.authors.join(', ')),
                              Text(book.source.name),
                              if (book.pageStream case final stream?)
                                Text(
                                  AppLocalizations.of(context).kavitaPageStream(
                                    stream.pageCount,
                                    stream.lastRead == null
                                        ? '—'
                                        : '${(stream.lastRead! + 1).clamp(1, stream.pageCount)}',
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Text(
                                book.source.kind == LibrarySourceKind.kavita &&
                                        book.originalFile == null
                                    ? l10n.kavitaDiscoveryOnly
                                    : downloaded
                                    ? l10n.sourceDownloaded
                                    : book.canReadOnline
                                    ? l10n.sourceOnlineAvailable
                                    : l10n.sourceNotDownloaded,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if ((book.source.kind != LibrarySourceKind.kavita ||
                        book.originalFile != null))
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (publication == null)
                            OutlinedButton(
                              onPressed: _busy
                                  ? null
                                  : () => _run(() async {
                                      await _add(book);
                                    }),
                              child: Text(l10n.addToLibrary),
                            )
                          else
                            OutlinedButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => PublicationDetailsPage(
                                    publication: publication,
                                  ),
                                ),
                              ),
                              child: Text(l10n.sourceOpenLibrary),
                            ),
                          if (book.source.kind == LibrarySourceKind.kavita &&
                              book.originalFile != null)
                            FilledButton.icon(
                              onPressed: _busy || snapshot.data == null
                                  ? null
                                  : () => _run(() => _kavita(book, read: true)),
                              icon: const Icon(Icons.menu_book_outlined),
                              label: Text(l10n.kavitaDownloadAndRead),
                            ),
                          if (book.canReadOnline)
                            FilledButton.icon(
                              onPressed:
                                  _busy ||
                                      snapshot.data == null ||
                                      (book.chapters.isEmpty &&
                                          book.source.kind !=
                                              LibrarySourceKind.kavita)
                                  ? null
                                  : () => _run(() => _read(book)),
                              icon: const Icon(Icons.menu_book_outlined),
                              label: Text(
                                book.pageStream?.lastRead == null
                                    ? l10n.onlineRead
                                    : l10n.continueReading,
                              ),
                            ),
                          if (!downloaded ||
                              book.source.kind == LibrarySourceKind.kavita ||
                              book.source.kind ==
                                  LibrarySourceKind.audiobookshelf)
                            OutlinedButton.icon(
                              onPressed:
                                  _busy ||
                                      snapshot.data == null ||
                                      (book.source.kind ==
                                              LibrarySourceKind
                                                  .audiobookshelf &&
                                          book.audioTracks.isEmpty)
                                  ? null
                                  : () => _run(() => _download(book)),
                              icon: const Icon(Icons.download_outlined),
                              label: Text(
                                book.source.kind == LibrarySourceKind.mansou
                                    ? l10n.serverDownload
                                    : l10n.downloadToDevice,
                              ),
                            ),
                        ],
                      ),
                    if (_busy) ...[
                      const SizedBox(height: 12),
                      LinearProgressIndicator(value: _fraction),
                      if (_transfer != null || _opdsTransfer != null)
                        TextButton(
                          onPressed: () {
                            _transfer?.isCancelled = true;
                            _opdsTransfer?.cancel();
                          },
                          child: Text(l10n.cancel),
                        ),
                    ],
                    if (_task != null) ...[
                      const SizedBox(height: 16),
                      Text(switch (_status?.status) {
                        'queued' => l10n.serverTaskQueued,
                        'running' => l10n.serverTaskRunning,
                        'paused' => l10n.serverTaskPaused,
                        'completed' => l10n.serverTaskCompleted,
                        'failed' => l10n.serverTaskFailed,
                        'cancelled' => l10n.serverTaskCancelled,
                        _ => l10n.loading,
                      }),
                      if (_status?.status == 'completed' && !downloaded)
                        FilledButton(
                          onPressed: _busy ? null : () => _run(_import),
                          child: Text(l10n.downloadToDevice),
                        )
                      else if (['queued', 'running'].contains(_status?.status))
                        LinearProgressIndicator(value: _status?.fraction),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (['queued', 'running'].contains(_status?.status))
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => _run(() => _taskAction('pause')),
                              child: Text(l10n.serverTaskPause),
                            ),
                          if (['paused', 'failed'].contains(_status?.status))
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => _run(
                                      () => _taskAction(
                                        _status?.status == 'failed'
                                            ? 'rerun'
                                            : 'resume',
                                      ),
                                    ),
                              child: Text(l10n.serverTaskResume),
                            ),
                          if ([
                            'queued',
                            'running',
                            'paused',
                          ].contains(_status?.status))
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => _run(() => _taskAction('cancel')),
                              child: Text(l10n.serverTaskCancel),
                            ),
                          TextButton(
                            onPressed: _refreshTask,
                            child: Text(l10n.retry),
                          ),
                        ],
                      ),
                    ],
                    if (_error != null)
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (book.description?.isNotEmpty == true)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(book.description!),
                      ),
                    if (snapshot.connectionState != ConnectionState.done)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: LinearProgressIndicator(),
                      ),
                    if (snapshot.hasError)
                      TextButton(
                        onPressed: () => setState(_load),
                        child: Text(l10n.sourceSearchFailed),
                      ),
                    if (book.canReadOnline ||
                        book.source.kind == LibrarySourceKind.kavita) ...[
                      const SizedBox(height: 16),
                      Text(
                        l10n.sourceChapters,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ],
                ),
              ),
              if (book.canReadOnline ||
                  book.source.kind == LibrarySourceKind.kavita)
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  sliver: SliverList.builder(
                    itemCount: book.chapters.length,
                    itemBuilder: (context, index) =>
                        book.chapters[index].books.isNotEmpty
                        ? ExpansionTile(
                            title: Text(book.chapters[index].title),
                            children: [
                              for (final original in book.chapters[index].books)
                                CatalogBookTile(book: original),
                            ],
                          )
                        : ListTile(
                            title: Text(book.chapters[index].title),
                            trailing:
                                book.canReadOnline ||
                                    book.chapters[index].books.isNotEmpty
                                ? const Icon(Icons.chevron_right)
                                : null,
                            onTap: !book.canReadOnline || _busy
                                ? null
                                : () => _run(
                                    () => _read(
                                      book,
                                      chapter: book.chapters[index],
                                    ),
                                  ),
                          ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
