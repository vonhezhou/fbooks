import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/webdav/sync_document.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/page_progress.dart';
import 'package:fbooks/application/webdav/progress_point.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

export 'package:fbooks/application/webdav/progress_point.dart';

typedef RemoteProgress = ({ProgressPoint point, String etag});

enum ProgressAction { equal, upload, download, conflict }

bool canSyncProgress(Publication book) =>
    SyncFormat.forBook(book) != null &&
    book.assets
            .where((a) => a.kind.isReadableLocalFile)
            .firstOrNull
            ?.location
            .scheme ==
        'file';

enum SyncResource {
  progress('fbooks', 4096),
  bookmarks('fbooks-bookmarks', 256 * 1024),
  highlights('fbooks-highlights', 256 * 1024);

  const SyncResource(this.prefix, this.limit);
  final String prefix;
  final int limit;
}

class ProgressTarget {
  ProgressTarget(String directory, this.login, {this.format = SyncFormat.epub})
    : root = webdavEndpoint(directory) {
    if (root.path == '/') throw ProgressFailure.directory;
    if (login.user.contains(':')) throw ProgressFailure.credentials;
  }
  final SyncFormat format;
  final Uri root;
  final RemoteFileLogin login;
  Uri resource(String digest, {SyncResource resource = SyncResource.progress}) {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
      throw ProgressFailure.invalid;
    }
    if (resource == SyncResource.highlights &&
        format != SyncFormat.epub &&
        format != SyncFormat.txt) {
      throw ProgressFailure.unsupported;
    }
    return root.resolve('${resource.prefix}-${format.name}-v1-$digest.json');
  }
}

abstract interface class ProgressRemote {
  Future<RemoteProgress?> read(
    ProgressTarget target,
    String digest,
    MansouImportCancellation cancel,
  );
  Future<void> write(
    ProgressTarget target,
    ProgressPoint point,
    String? etag,
    MansouImportCancellation cancel,
  );
}

typedef LocalProgress = ({
  Publication book,
  ReadingProgress? progress,
  String? activeDigest,
  String stamp,
});

abstract interface class ProgressStore {
  Future<LocalProgress> load(String id, Uri root);
  Future<ProgressPoint?> baseline(String key, {bool refresh = false});
  Future<void> confirm(String key, ProgressPoint point);
  Future<void> save(
    LocalProgress expected,
    Uri root,
    AnnotationSourceIdentity source,
    ReadingProgress progress,
  );
}

typedef ProgressPreview = ({
  String stamp,
  String key,
  ProgressPoint? local,
  RemoteProgress? remote,
  ProgressPoint? base,
  bool recovering,
  ProgressAction action,
  int? localPercent,
  int? remotePercent,
});

ProgressAction compareProgress(
  ProgressPoint? local,
  ProgressPoint? remote,
  ProgressPoint? base,
) {
  if (remote == null) {
    if (base != null || local == null) throw ProgressFailure.missing;
    return ProgressAction.upload;
  }
  if (local == null) return ProgressAction.download;
  if (local == remote) return ProgressAction.equal;
  if (local == base) return ProgressAction.download;
  if (remote == base) return ProgressAction.upload;
  return ProgressAction.conflict;
}

class EpubProgressSync {
  EpubProgressSync(this.store, this.remote, this.sessions, {this.loadPages});
  final LoadProgressPages? loadPages;
  final ProgressStore store;
  final ProgressRemote remote;
  final FlowReadingSessionFactory sessions;
  final _active = <String>{};

  Future<ProgressPreview> inspect(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel, {
    bool recover = false,
  }) => _run(id, target, cancel, recover: recover);

  /// 打开只自动下载，关闭只自动上传。冲突交给手动确认流程。
  Future<ProgressPreview> openReader(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel,
  ) => _run(id, target, cancel, automatic: ProgressAction.download);

  Future<ProgressPreview> closeReader(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel,
    String openedKey,
  ) => _run(
    id,
    target,
    cancel,
    automatic: ProgressAction.upload,
    openedKey: openedKey,
  );

  Future<void> apply(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel,
    ProgressPreview expected,
    ProgressAction choice,
  ) async {
    await _run(
      id,
      target,
      cancel,
      expected: expected,
      choice: choice,
      recover: expected.recovering,
    );
  }

  // 不删除旧记录。只有平台重读后仍能确认损坏，才允许无基线比较。
  Future<void> _requireCorruptBaseline(String key) async {
    try {
      await store.baseline(key, refresh: true);
    } on ProgressFailure catch (error) {
      if (error == ProgressFailure.corruptBaseline) return;
      rethrow;
    }
    throw ProgressFailure.changed;
  }

  Future<ProgressPreview> _run(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel, {
    bool recover = false,
    ProgressPreview? expected,
    ProgressAction? choice,
    ProgressAction? automatic,
    String? openedKey,
  }) async {
    return withDocument(id, target, cancel, (
      state,
      target,
      document,
      key,
    ) async {
      if (openedKey != null && openedKey != key) throw ProgressFailure.changed;
      final source = document.source;
      final digest = source.sha256;
      if (expected != null &&
          (expected.key != key || expected.stamp != state.stamp)) {
        throw ProgressFailure.changed;
      }
      final saved = state.progress;
      final local = saved == null ? null : await document.local(saved.locator);
      if (recover) await _requireCorruptBaseline(key);
      final base = recover ? null : await store.baseline(key);
      cancel.check();
      final other = await remote.read(target, digest, cancel);
      for (final point in [base, other?.point].nonNulls) {
        await document.resolve(point);
      }
      // 恢复时没有可靠基线，不能把远端缺失视为首次上传。
      if (recover && other == null) throw ProgressFailure.missing;
      // 新书两端均无进度时允许进入，等本机第一次成功保存后再创建远端文件。
      final empty =
          automatic != null && local == null && other == null && base == null;
      final action = empty
          ? ProgressAction.equal
          : compareProgress(local, other?.point, base);
      final preview = (
        stamp: state.stamp,
        key: key,
        local: local,
        remote: other,
        base: base,
        recovering: recover,
        action: action,
        localPercent: document.percentage(local),
        remotePercent: document.percentage(other?.point),
      );
      if (expected != null && expected != preview) {
        throw ProgressFailure.changed;
      }
      // 网络等待期间，书籍、当前版本或阅读位置都可能变化。
      if ((await store.load(id, target.root)).stamp != state.stamp) {
        throw ProgressFailure.changed;
      }
      cancel.check();
      if (empty ||
          (expected == null &&
              action != ProgressAction.equal &&
              action != automatic)) {
        return preview;
      }
      if (recover) {
        await _requireCorruptBaseline(key);
        cancel.check();
      }
      final selected = choice ?? action;
      final validChoice = action == ProgressAction.conflict
          ? selected == ProgressAction.upload ||
                selected == ProgressAction.download
          : selected == action;
      if (!validChoice) {
        throw ProgressFailure.changed;
      }
      if (selected == ProgressAction.upload) {
        var unconfirmed = ProgressFailure.unavailable;
        try {
          await remote.write(target, local!, other?.etag, cancel);
        } on ProgressFailure catch (error) {
          // 超时可能发生在服务器已经写入之后。只读回，不自动重发。
          if (error != ProgressFailure.unavailable &&
              error != ProgressFailure.network) {
            rethrow;
          }
          unconfirmed = error;
        }
        cancel.check();
        final confirmed = await remote.read(target, digest, cancel);
        // 写入失败后读回原状态，不能把服务不可用误报为另一设备修改了进度。
        if (confirmed == other) throw unconfirmed;
        if (confirmed?.point != local) throw ProgressFailure.changed;
      } else if (selected == ProgressAction.download) {
        final point = other!.point;
        final locator = await document.resolve(point);
        cancel.check();
        await store.save(
          state,
          target.root,
          source,
          ReadingProgress(
            publicationId: id,
            locator: locator,
            updatedAt: DateTime.now(),
            progression: document.progression(point),
          ),
        );
      }
      // 先提交进度，后记录基线。中途退出时下次按两端实际值重新比较。
      await store.confirm(
        key,
        selected == ProgressAction.download ? other!.point : local!,
      );
      if (selected == ProgressAction.upload &&
          (await store.load(id, target.root)).stamp != state.stamp) {
        throw ProgressFailure.changed;
      }
      return preview;
    });
  }

  Future<T> withDocument<T>(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel,
    Future<T> Function(LocalProgress, ProgressTarget, SyncDocument, String) run,
  ) async {
    if (!_active.add(id)) throw ProgressFailure.busy;
    FlowReadingSession? opened;
    try {
      cancel.check();
      final state = await store.load(id, target.root);
      if (!canSyncProgress(state.book)) throw ProgressFailure.unsupported;
      final format = SyncFormat.forBook(state.book)!;
      target = ProgressTarget(
        target.root.toString(),
        target.login,
        format: format,
      );
      if (state.progress?.locator case PdfPageLocator(textRanges: final ranges)
          when ranges.isNotEmpty) {
        throw ProgressFailure.unsupported;
      }
      final paged = format == SyncFormat.pdf || format == SyncFormat.cbz;
      if (paged && loadPages == null) throw ProgressFailure.unsupported;
      final pages = paged ? await loadPages!(state.book, cancel) : null;
      final session = opened = paged ? null : await sessions.open(state.book);
      final source =
          pages?.source ??
          (session is FlowAnnotationEvidenceReadingSession
              ? (session as FlowAnnotationEvidenceReadingSession)
                    .annotationSourceIdentity
              : null);
      if (source == null || source.scope != 'original-file') {
        throw ProgressFailure.unsupported;
      }
      final digest = source.sha256;
      if (state.activeDigest != null && state.activeDigest != digest) {
        throw ProgressFailure.changed;
      }
      final key = sha256
          .convert(
            utf8.encode(
              jsonEncode([
                id,
                target.root.toString(),
                target.login.user,
                digest,
                if (format != SyncFormat.epub) format.name,
              ]),
            ),
          )
          .toString();
      cancel.check();
      return await run(
        state,
        target,
        SyncDocument(source, format, session, pages),
        key,
      );
    } finally {
      _active.remove(id);
      await opened?.close();
    }
  }
}
