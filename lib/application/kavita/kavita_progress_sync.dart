import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';

/// 只保存目标端点要求的非秘密身份，不保存认证信息。
class KavitaProgressTarget {
  const KavitaProgressTarget({
    required this.library,
    required this.series,
    required this.volume,
    required this.chapter,
    required this.pages,
    required this.identity,
    required this.locators,
    this.pdf = false,
    this.localOriginal = true,
    this.credentialDigest,
  });
  final int library, series, volume, chapter, pages;
  final String identity;
  final String? credentialDigest;
  final bool pdf, localOriginal;
  final List<ReadingLocator> locators;
}

class KavitaRemoteProgress {
  const KavitaRemoteProgress(this.page, this.modified, {this.scrollId});
  final int page;
  final String modified;
  final String? scrollId;
  bool same(KavitaRemoteProgress other) =>
      page == other.page &&
      modified == other.modified &&
      scrollId == other.scrollId;
  Map<String, Object?> toJson() => {
    'page': page,
    'modified': modified,
    'scroll': scrollId,
  };
  factory KavitaRemoteProgress.fromJson(Map<String, dynamic> value) =>
      KavitaRemoteProgress(
        value['page'] as int,
        value['modified'] as String,
        scrollId: value['scroll'] as String?,
      );
}

abstract interface class KavitaProgressClient {
  Future<KavitaRemoteProgress> readProgress(
    Publication publication,
    KavitaProgressTarget target,
    MansouImportCancellation cancellation,
  );
  Future<void> writeProgress(
    Publication publication,
    KavitaProgressTarget target,
    int page,
    MansouImportCancellation cancellation,
  );
}

abstract interface class KavitaProgressTargetResolver {
  Future<KavitaProgressTarget> resolve(
    Publication publication,
    MansouImportCancellation cancellation,
  );
  Future<void> verifyPage(
    KavitaProgressTarget target,
    int page,
    MansouImportCancellation cancellation,
  );
}

class KavitaSyncLocal {
  const KavitaSyncLocal(
    this.publication,
    this.progress,
    this.stamp,
    this.record,
  );
  final Publication publication;
  final ReadingProgress? progress;
  final String stamp;
  final KavitaSyncRecord? record;
}

/// 上次基线及最近一次确认前快照。失败或进程退出后不自动重放写请求。
class KavitaSyncRecord {
  const KavitaSyncRecord({
    this.identity,
    this.localPage,
    this.remote,
    this.operation,
    this.beforeLocal,
    this.beforeRemote,
    this.targetPage,
  });
  final String? identity;
  final int? localPage, targetPage;
  final KavitaRemoteProgress? remote, beforeRemote;
  final String? operation;
  final ReadingProgress? beforeLocal;
}

abstract interface class KavitaSyncStore {
  Future<KavitaSyncLocal> load(String publicationId);

  /// 在同一事务内重核来源、原件、位置和版本代次，再更新位置与同步记录。
  Future<KavitaSyncLocal> commit(
    KavitaSyncLocal expected,
    KavitaSyncRecord record, {
    ReadingProgress? progress,
  });
}

enum KavitaSyncStatus {
  firstSync,
  same,
  localChanged,
  remoteChanged,
  conflict,
  pending,
}

enum KavitaSyncDirection { upload, adopt }

class KavitaSyncPreview {
  const KavitaSyncPreview(
    this.local,
    this.target,
    this.remote,
    this.localPage,
    this.status,
  );
  final KavitaSyncLocal local;
  final KavitaProgressTarget target;
  final KavitaRemoteProgress remote;
  final int? localPage;
  final KavitaSyncStatus status;
  bool get canUpload =>
      localPage != null &&
      (target.localOriginal || local.record?.identity == target.identity);
}

class KavitaSyncChanged implements Exception {
  const KavitaSyncChanged();
}

class KavitaSyncUnsupported implements Exception {
  const KavitaSyncUnsupported();
}

class KavitaProgressSync {
  KavitaProgressSync(
    this.store,
    this.resolver,
    this.client, {
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;
  final KavitaSyncStore store;
  final KavitaProgressTargetResolver resolver;
  final KavitaProgressClient client;
  final DateTime Function() now;
  final _active = <String>{};

  int? pageFor(ReadingProgress? progress, KavitaProgressTarget target) {
    if (progress == null) return null;
    final page = switch (progress.locator) {
      ComicPageLocator(:final pageIndex) when !target.pdf => pageIndex,
      PdfPageLocator(:final pageNumber) when target.pdf => pageNumber,
      _ => throw const KavitaSyncUnsupported(),
    };
    if (page < (target.pdf ? 1 : 0) ||
        page > (target.pdf ? target.pages : target.pages - 1)) {
      throw const KavitaSyncUnsupported();
    }
    // 本地到达末页不等于明确完成，不伪造服务端 pages 完成标记。
    return page;
  }

  Future<KavitaSyncPreview> preview(
    String id,
    MansouImportCancellation cancel,
  ) async {
    final local = await store.load(id);
    final target = await resolver.resolve(local.publication, cancel);
    cancel.check();
    final remote = await client.readProgress(local.publication, target, cancel);
    _validateRemote(remote, target);
    final current = await store.load(id);
    if (current.stamp != local.stamp) throw const KavitaSyncChanged();
    final page = pageFor(local.progress, target);
    for (final position in {remote.page, ?page}) {
      await resolver.verifyPage(target, position, cancel);
    }
    cancel.check();
    final record = local.record;
    if (record?.identity != null && record?.identity != target.identity) {
      throw const KavitaOriginalChanged();
    }
    final status = record?.operation != null
        ? KavitaSyncStatus.pending
        : record?.identity != target.identity || record?.remote == null
        ? KavitaSyncStatus.firstSync
        : page == record?.localPage && remote.page == record?.remote?.page
        ? KavitaSyncStatus.same
        : page != record?.localPage && remote.page != record?.remote?.page
        ? KavitaSyncStatus.conflict
        : page != record?.localPage
        ? KavitaSyncStatus.localChanged
        : remote.page != record?.remote?.page
        ? KavitaSyncStatus.remoteChanged
        : KavitaSyncStatus.conflict;
    return KavitaSyncPreview(local, target, remote, page, status);
  }

  void _validateRemote(
    KavitaRemoteProgress remote,
    KavitaProgressTarget target,
  ) {
    if (remote.page < 0 ||
        remote.page > target.pages ||
        (remote.scrollId != null && remote.scrollId!.isNotEmpty)) {
      throw const KavitaSyncUnsupported();
    }
  }

  Future<void> confirm(
    KavitaSyncPreview preview,
    KavitaSyncDirection direction,
    MansouImportCancellation cancel,
  ) async {
    final id = preview.local.publication.id;
    if (!_active.add(id)) throw const KavitaSyncChanged();
    try {
      // 确认只对当前预览有效；资源、任一端位置或同步记录变化都必须重新预览。
      final fresh = await this.preview(id, cancel);
      if (fresh.local.stamp != preview.local.stamp ||
          fresh.target.identity != preview.target.identity ||
          !fresh.remote.same(preview.remote)) {
        throw const KavitaSyncChanged();
      }
      if (direction == KavitaSyncDirection.upload && !fresh.canUpload) {
        throw const KavitaSyncUnsupported();
      }
      final targetPage = direction == KavitaSyncDirection.upload
          ? fresh.localPage
          : fresh.remote.page;
      if (targetPage == null) throw const KavitaSyncUnsupported();
      cancel.check();
      if (fresh.local.progress?.locator case final ComicPageLocator locator
          when direction == KavitaSyncDirection.upload) {
        final verified = fresh.target.locators[targetPage] as ComicPageLocator;
        if ((locator.pageFingerprint != null &&
                locator.pageFingerprint != verified.pageFingerprint) ||
            (locator.documentRevision != null &&
                locator.documentRevision != verified.documentRevision) ||
            (locator.chapterId != null &&
                locator.chapterId != '${fresh.target.chapter}')) {
          throw const KavitaSyncUnsupported();
        }
      }
      if (direction == KavitaSyncDirection.adopt) {
        final index = (fresh.target.pdf ? targetPage - 1 : targetPage).clamp(
          0,
          fresh.target.pages - 1,
        );
        // 相同页码时保留本地页内范围和指纹，不无故降级原定位。
        final progress = fresh.localPage == targetPage
            ? fresh.local.progress
            : ReadingProgress(
                publicationId: id,
                locator: fresh.target.locators[index],
                updatedAt: now(),
                progression: targetPage == fresh.target.pages
                    ? 1
                    : (fresh.target.pages <= 1
                          ? 0
                          : index / (fresh.target.pages - 1)),
              );
        await store.commit(
          fresh.local,
          KavitaSyncRecord(
            identity: fresh.target.identity,
            localPage: pageFor(progress, fresh.target),
            remote: fresh.remote,
            beforeLocal: fresh.local.progress,
            beforeRemote: fresh.remote,
          ),
          progress: progress,
        );
        return;
      }
      // 先持久化意图和两端快照；网络错误包含“服务器已写但回执丢失”，不能自动重试。
      final staged = await store.commit(
        fresh.local,
        KavitaSyncRecord(
          identity: fresh.target.identity,
          localPage: fresh.local.record?.localPage,
          remote: fresh.local.record?.remote,
          operation: 'upload-unconfirmed',
          targetPage: targetPage,
          beforeLocal: fresh.local.progress,
          beforeRemote: fresh.remote,
        ),
      );
      cancel.check();
      final remote = await client.readProgress(
        staged.publication,
        fresh.target,
        cancel,
      );
      if (!remote.same(fresh.remote)) throw const KavitaSyncChanged();
      if ((await store.load(id)).stamp != staged.stamp) {
        throw const KavitaSyncChanged();
      }
      cancel.check();
      await client.writeProgress(
        staged.publication,
        fresh.target,
        targetPage,
        cancel,
      );
      final after = await client.readProgress(
        staged.publication,
        fresh.target,
        cancel,
      );
      _validateRemote(after, fresh.target);
      if (after.page != targetPage) throw const KavitaSyncChanged();
      cancel.check();
      await store.commit(
        staged,
        KavitaSyncRecord(
          identity: fresh.target.identity,
          localPage: targetPage,
          remote: after,
          beforeLocal: fresh.local.progress,
          beforeRemote: fresh.remote,
        ),
      );
    } finally {
      _active.remove(id);
    }
  }
}
