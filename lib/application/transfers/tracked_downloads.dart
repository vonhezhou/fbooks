import 'package:fbooks/application/audiobookshelf/audiobookshelf_ebook.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/remote_files/remote_file_importer.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';

import 'dart:async';

import 'package:fbooks/application/audiobookshelf/audiobookshelf_client.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_url_importer.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_download_importer.dart';
import 'package:fbooks/application/opds/opds_acquisition_importer.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';

/// 复用原下载器的提交与回滚边界，仅统一生命周期和可观察状态。
class TrackedDownloads {
  TrackedDownloads({
    required this.tasks,
    required this.opdsImporter,
    required this.mansouImporter,
    required this.audioImporter,
    required this.urlImporter,
    this.remoteFileImporter,
    this.ebooks,
    this.kavitaImporter,
    this.pluginImporter,
  });
  final Future<Publication> Function(
    CatalogBook,
    MansouImportCancellation,
    void Function(double)?,
  )?
  pluginImporter;
  final AudiobookshelfEbooks Function()? ebooks;
  final RemoteFileImporter Function(LibrarySourceKind)? remoteFileImporter;
  final KavitaImporter Function()? kavitaImporter;
  final TransferTasks tasks;
  final OpdsAcquisitionImporter Function() opdsImporter;
  final MansouDownloadImporter Function() mansouImporter;
  final AudiobookshelfImporter Function() audioImporter;
  final PublicationUrlImporter Function() urlImporter;
  final _active = <String, Future<Object>>{};

  Future<T> _run<T extends Object>({
    required String key,
    required String title,
    required Future<T> Function(String id, bool retrying) operation,
    required void Function() cancel,
    required bool Function() cancelled,
  }) {
    final active = _active[key];
    if (active != null) return active.then((value) => value as T);
    late final String id;
    Future<T> execute(bool retrying) {
      final running = _active[key];
      if (running != null) return running.then((value) => value as T);
      final completion = Completer<T>();
      _active[key] = completion.future;
      Future<void> perform() async {
        tasks.update(id, TransferStage.transferring, receivedBytes: 0);
        try {
          final result = await operation(id, retrying);
          tasks.update(id, TransferStage.completed);
          completion.complete(result);
        } catch (error, stackTrace) {
          tasks.update(
            id,
            cancelled() ? TransferStage.cancelled : TransferStage.failed,
            error: cancelled() ? null : 'download',
          );
          completion.completeError(error, stackTrace);
        } finally {
          _active.remove(key);
        }
      }

      unawaited(perform());
      return completion.future;
    }

    id = tasks.add(
      title: title,
      kind: TransferKind.download,
      cancel: cancel,
      retry: () async {
        await execute(true);
      },
    );
    return execute(false);
  }

  Future<Publication> remoteFile(LibrarySource source, RemoteFileEntry entry) {
    return _file(
      entry.identity(source),
      entry.name,
      (token, progress, committing) => remoteFileImporter!(source.kind).acquire(
        source,
        entry,
        token,
        progress: (n) => progress(n, entry.size!),
        committing: committing,
      ),
    );
  }

  Future<Publication> ebook(Publication audio) => _file(
    ebookOrigin(audio)!,
    audio.title,
    (token, progress, committing) => ebooks!().acquire(
      audio,
      token,
      progress: progress,
      committing: committing,
    ),
  );

  Future<Publication> _file(
    Uri origin,
    String title,
    Future<Publication> Function(
      MansouImportCancellation,
      void Function(int, int),
      void Function(),
    )
    acquire,
  ) {
    var token = MansouImportCancellation();
    return _run(
      key: origin.toString(),
      title: title,
      cancel: () => token.isCancelled = true,
      cancelled: () => token.isCancelled,
      operation: (id, retrying) {
        if (retrying) {
          token = MansouImportCancellation();
          tasks.setCancellation(id, () => token.isCancelled = true);
        }
        return acquire(
          token,
          (received, total) => tasks.update(
            id,
            TransferStage.transferring,
            receivedBytes: received,
            totalBytes: total,
            fraction: received / total,
          ),
          () {
            tasks.setCancellation(id, null);
            tasks.update(id, TransferStage.importing);
          },
        );
      },
    );
  }

  Future<Publication> opds({
    required LibrarySource source,
    required OpdsPublication publication,
    required OpdsAcquisition acquisition,
    OpdsDownloadCancellation? cancellation,
    void Function(OpdsDownloadProgress)? onProgress,
  }) {
    var token = cancellation ?? OpdsDownloadCancellation();
    return _run(
      key: 'opds:${source.id}:${acquisition.href}',
      title: publication.title,
      cancel: () => token.cancel(),
      cancelled: () => token.isCancelled,
      operation: (id, retrying) {
        if (retrying) token = OpdsDownloadCancellation();
        return opdsImporter().acquire(
          source: source,
          publication: publication,
          acquisition: acquisition,
          cancellation: token,
          onProgress: (value) {
            tasks.update(
              id,
              value.fraction == 1
                  ? TransferStage.importing
                  : TransferStage.transferring,
              receivedBytes: value.receivedBytes,
              totalBytes: value.totalBytes,
              fraction: value.fraction,
            );
            onProgress?.call(value);
          },
        );
      },
    );
  }

  Future<Publication> mansou({
    required LibrarySource source,
    required MansouDownload download,
    required PublicationFormat format,
    required MansouImportCancellation cancellation,
    void Function(double?)? onProgress,
  }) {
    var token = cancellation;
    return _run(
      key: 'mansou:${download.identity(source)}',
      title: download.title,
      cancel: () => token.isCancelled = true,
      cancelled: () => token.isCancelled,
      operation: (id, retrying) {
        if (retrying) token = MansouImportCancellation();
        return mansouImporter().acquire(
          source: source,
          download: download,
          format: format,
          cancellation: token,
          onProgress: (fraction) {
            tasks.update(
              id,
              fraction == 1
                  ? TransferStage.importing
                  : TransferStage.transferring,
              fraction: fraction,
            );
            onProgress?.call(fraction);
          },
        );
      },
    );
  }

  Future<Publication> audio(
    CatalogBook book,
    MansouImportCancellation cancellation, {
    void Function(double)? onProgress,
  }) {
    var token = cancellation;
    return _run(
      key: 'audio:${book.identity}',
      title: book.title,
      cancel: () => token.isCancelled = true,
      cancelled: () => token.isCancelled,
      operation: (id, retrying) {
        if (retrying) token = MansouImportCancellation();
        return audioImporter().acquire(
          book,
          token,
          onProgress: (fraction) {
            tasks.update(
              id,
              fraction == 1
                  ? TransferStage.importing
                  : TransferStage.transferring,
              fraction: fraction,
            );
            onProgress?.call(fraction);
          },
        );
      },
    );
  }

  Future<Publication> plugin(
    CatalogBook book,
    MansouImportCancellation cancellation, {
    void Function(double)? onProgress,
  }) {
    var token = cancellation;
    return _run(
      key: 'plugin:${book.identity}',
      title: book.title,
      cancel: () => token.isCancelled = true,
      cancelled: () => token.isCancelled,
      operation: (id, retrying) {
        if (retrying) token = MansouImportCancellation();
        return pluginImporter!(book, token, (fraction) {
          tasks.update(
            id,
            fraction == 1
                ? TransferStage.importing
                : TransferStage.transferring,
            fraction: fraction,
          );
          onProgress?.call(fraction);
        });
      },
    );
  }

  Future<Publication> kavita(
    CatalogBook book,
    MansouImportCancellation cancellation, {
    void Function(double)? onProgress,
  }) {
    var token = cancellation;
    return _run(
      key: 'kavita:${book.identity}',
      title: book.title,
      cancel: () => token.isCancelled = true,
      cancelled: () => token.isCancelled,
      operation: (id, retrying) {
        if (retrying) token = MansouImportCancellation();
        return kavitaImporter!().acquire(
          book,
          token,
          onProgress: (fraction) {
            tasks.update(
              id,
              fraction == 1
                  ? TransferStage.importing
                  : TransferStage.transferring,
              fraction: fraction,
            );
            onProgress?.call(fraction);
          },
        );
      },
    );
  }

  Future<LocalPublicationImportResult> url(
    Uri uri, {
    UrlImportCancellation? cancellation,
    void Function(UrlImportProgress)? onProgress,
  }) {
    var token = cancellation ?? UrlImportCancellation();
    // 路径与查询参数可能包含私人信息，任务标题只展示主机名。
    return _run(
      key: 'url:$uri',
      title: uri.host,
      cancel: () => token.cancel(),
      cancelled: () => token.isCancelled,
      operation: (id, retrying) {
        if (retrying) token = UrlImportCancellation();
        return urlImporter().import(
          uri,
          cancellation: token,
          onProgress: (value) {
            tasks.update(
              id,
              value.importing
                  ? TransferStage.importing
                  : TransferStage.transferring,
              receivedBytes: value.receivedBytes,
              totalBytes: value.totalBytes,
              fraction: value.fraction,
            );
            onProgress?.call(value);
          },
        );
      },
    );
  }
}
