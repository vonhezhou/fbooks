import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/library/presentation/publication_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String mansouErrorMessage(BuildContext context, Object error) {
  final l10n = AppLocalizations.of(context);
  if (error is MansouRequestException &&
      [401, 403].contains(error.statusCode)) {
    return l10n.mansouAuthenticationFailed;
  }
  return l10n.mansouRequestFailed;
}

class MansouDownloadsPage extends ConsumerWidget {
  const MansouDownloadsPage({super.key, required this.source});

  final LibrarySource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final downloads = ref.watch(mansouDownloadsProvider(source));
    return Scaffold(
      appBar: fbooksAppBar(
        title: Text('Mansou · ${source.name}'),
        actions: [
          IconButton(
            tooltip: l10n.retry,
            onPressed: () => ref.invalidate(mansouDownloadsProvider(source)),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: downloads.when(
        data: (items) => items.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l10n.mansouNoDownloads),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                itemBuilder: (context, index) => _DownloadTile(
                  key: ValueKey('${items[index].kind.name}:${items[index].id}'),
                  source: source,
                  download: items[index],
                ),
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(mansouErrorMessage(context, error)),
                TextButton(
                  onPressed: () =>
                      ref.invalidate(mansouDownloadsProvider(source)),
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DownloadTile extends ConsumerStatefulWidget {
  const _DownloadTile({
    super.key,
    required this.source,
    required this.download,
  });

  final LibrarySource source;
  final MansouDownload download;

  @override
  ConsumerState<_DownloadTile> createState() => _DownloadTileState();
}

class _DownloadTileState extends ConsumerState<_DownloadTile> {
  MansouImportCancellation? _cancellation;
  double? _progress;
  String? _error;
  Publication? _publication;

  @override
  void dispose() {
    _cancellation?.isCancelled = true;
    super.dispose();
  }

  Future<void> _import(PublicationFormat format) async {
    if (_cancellation != null) return;
    final cancellation = MansouImportCancellation();
    setState(() {
      _cancellation = cancellation;
      _progress = null;
      _error = null;
    });
    try {
      final publication = await ref
          .read(mansouDownloadImporterProvider)
          .acquire(
            source: widget.source,
            download: widget.download,
            format: format,
            cancellation: cancellation,
            onProgress: (value) {
              if (mounted) setState(() => _progress = value);
            },
          );
      if (mounted) setState(() => _publication = publication);
    } on MansouImportCancelled {
      // 取消保留服务器任务，用户可再次导入。
    } catch (error) {
      if (mounted) setState(() => _error = mansouErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => _cancellation = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final identity = widget.download.identity(widget.source);
    final publication =
        _publication ??
        ref
            .watch(libraryPublicationsProvider)
            .asData
            ?.value
            .where(
              (item) => item.assets.any((asset) => asset.location == identity),
            )
            .firstOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.download.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              widget.download.kind == MansouDownloadKind.comic
                  ? l10n.comicFormat
                  : l10n.ebookFormat,
            ),
            if (widget.download.authors.isNotEmpty)
              Text(widget.download.authors.join(', ')),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 12),
            if (_cancellation != null) ...[
              LinearProgressIndicator(value: _progress),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => _cancellation!.isCancelled = true,
                  child: Text(l10n.cancel),
                ),
              ),
            ] else if (publication != null)
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) =>
                            PublicationDetailsPage(publication: publication),
                      ),
                    );
                    if (!mounted) return;
                    final refreshed = await ref
                        .read(publicationRepositoryProvider)
                        .findById(publication.id);
                    if (mounted) setState(() => _publication = refreshed);
                  },
                  child: Text(l10n.mansouViewBook),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final format in widget.download.formats)
                    FilledButton.icon(
                      onPressed: () => _import(format),
                      icon: const Icon(Icons.download_outlined),
                      label: Text(
                        l10n.mansouImportFormat(
                          PublicationFormatDetector.extensionFor(format)
                              .toUpperCase(),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
