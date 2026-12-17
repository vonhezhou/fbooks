import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/flow_page_index.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';

typedef ProgressPoint = ({
  String digest,
  int chapter,
  String revision,
  int start,
});
typedef RemoteProgress = ({ProgressPoint point, String etag});

enum ProgressAction { equal, upload, download, conflict }

enum ProgressFailure implements Exception {
  directory,
  credentials,
  baseline,
  corruptBaseline,
  secureConnection,
  network,
  changed,
  unsupported,
  unavailable,
  missing,
  invalid,
  busy,
}

bool canSyncEpub(Publication book) =>
    book.format == PublicationFormat.epub &&
    book.assets.any((a) => a.kind.isReadableLocalFile);

class ProgressTarget {
  ProgressTarget(String directory, this.login)
    : root = webdavEndpoint(directory) {
    if (root.path == '/') throw ProgressFailure.directory;
    if (login.user.contains(':')) throw ProgressFailure.credentials;
  }
  final Uri root;
  final RemoteFileLogin login;
  Uri resource(String digest) {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
      throw ProgressFailure.invalid;
    }
    return root.resolve('fbooks-epub-v1-$digest.json');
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
  EpubProgressSync(this.store, this.remote, this.sessions);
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
  }) async {
    if (!_active.add(id)) throw ProgressFailure.busy;
    FlowReadingSession? opened;
    try {
      cancel.check();
      final state = await store.load(id, target.root);
      if (!canSyncEpub(state.book)) throw ProgressFailure.unsupported;
      final session = opened = await sessions.open(state.book);
      final source = session is FlowAnnotationEvidenceReadingSession
          ? (session as FlowAnnotationEvidenceReadingSession)
                .annotationSourceIdentity
          : null;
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
              ]),
            ),
          )
          .toString();
      if (expected != null &&
          (expected.key != key || expected.stamp != state.stamp)) {
        throw ProgressFailure.changed;
      }
      final chapters = session.document.chapters;
      final indices = <int, FlowTextIndex>{};
      Future<FlowTextIndex> index(int chapter) async {
        if (chapter < 0 || chapter >= chapters.length) {
          throw ProgressFailure.invalid;
        }
        if (indices[chapter] case final cached?) return cached;
        final loaded = session is FlowSearchReadingSession
            ? await (session as FlowSearchReadingSession).loadSearchChapter(
                chapter,
              )
            : await session.loadChapter(chapter);
        return indices[chapter] = FlowTextIndex(loaded);
      }

      ProgressPoint? local;
      if (state.progress case final saved?) {
        final locator = saved.locator;
        if (locator is! TextOffsetLocator || locator.textRange == null) {
          throw ProgressFailure.unsupported;
        }
        final range = locator.textRange!;
        final current = await index(locator.chapterIndex);
        if (current.validate(range) != TextRangeStatus.resolved) {
          throw ProgressFailure.unsupported;
        }
        local = (
          digest: digest,
          chapter: locator.chapterIndex,
          revision: range.revision,
          start: range.start,
        );
      }
      if (recover) await _requireCorruptBaseline(key);
      final base = recover ? null : await store.baseline(key);
      cancel.check();
      final other = await remote.read(target, digest, cancel);
      for (final point in [base, other?.point].nonNulls) {
        final current = await index(point.chapter);
        if (point.digest != digest ||
            point.revision != current.revision ||
            point.start < 0 ||
            point.start > current.end) {
          throw ProgressFailure.invalid;
        }
      }
      // 恢复时没有可靠基线，不能把远端缺失视为首次上传。
      if (recover && other == null) throw ProgressFailure.missing;
      final action = compareProgress(local, other?.point, base);
      // 章内百分比只用于帮助选择，不参与版本或进度比较。
      int? percentage(ProgressPoint? point) {
        if (point == null) return null;
        final length = indices[point.chapter]!.end;
        return length == 0 ? 0 : (100 * point.start / length).floor();
      }

      final preview = (
        stamp: state.stamp,
        key: key,
        local: local,
        remote: other,
        base: base,
        recovering: recover,
        action: action,
        localPercent: percentage(local),
        remotePercent: percentage(other?.point),
      );
      if (expected != null && expected != preview) {
        throw ProgressFailure.changed;
      }
      // 网络等待期间，书籍、当前版本或阅读位置都可能变化。
      if ((await store.load(id, target.root)).stamp != state.stamp) {
        throw ProgressFailure.changed;
      }
      cancel.check();
      if (expected == null && action != ProgressAction.equal) return preview;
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
        final current = indices[point.chapter]!;
        final locator = TextOffsetLocator(
          chapterIndex: point.chapter,
          chapterId: current.chapterKey,
          offset: 0,
          textRange: current.range(point.start, point.start),
        );
        final pages = FlowPageIndex(
          characterCounts: [
            for (final c in chapters)
              c.estimatedCharacterCount ?? c.text.length,
          ],
          charactersPerPage: 1,
        );
        await store.save(
          state,
          target.root,
          source,
          ReadingProgress(
            publicationId: id,
            locator: locator,
            updatedAt: DateTime.now(),
            progression: pages.progression(
              point.chapter,
              point.start / (current.end == 0 ? 1 : current.end),
            ),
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
    } finally {
      _active.remove(id);
      await opened?.close();
    }
  }
}
