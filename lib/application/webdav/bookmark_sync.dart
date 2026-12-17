import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

typedef LocalBookmarks = ({String stamp, List<ReadingLocator> locators});
typedef RemoteBookmarks = ({String etag, Set<ProgressPoint> points});

abstract interface class BookmarkSyncStore {
  Future<LocalBookmarks> load(String id);
  Future<void> append(
    LocalProgress book,
    Uri root,
    String stamp,
    Map<ReadingLocator, String> additions,
    MansouImportCancellation cancel,
  );
}

abstract interface class BookmarkRemote {
  Future<RemoteBookmarks?> readBookmarks(
    ProgressTarget target,
    String digest,
    MansouImportCancellation cancel,
  );
  Future<void> writeBookmarks(
    ProgressTarget target,
    String digest,
    Set<ProgressPoint> points,
    String? etag,
    MansouImportCancellation cancel,
  );
}

typedef BookmarkPreview = ({
  String key,
  String bookStamp,
  String localStamp,
  String? etag,
  int upload,
  int download,
});

class BookmarkSync {
  BookmarkSync(this.progress, this.store, this.remote);
  final EpubProgressSync progress;
  final BookmarkSyncStore store;
  final BookmarkRemote remote;

  Future<BookmarkPreview> inspect(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel,
  ) => _run(id, target, cancel);

  Future<void> merge(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel,
    BookmarkPreview preview,
    String Function(ProgressPoint) name,
  ) async {
    await _run(id, target, cancel, expected: preview, name: name);
  }

  Future<BookmarkPreview> _run(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel, {
    BookmarkPreview? expected,
    String Function(ProgressPoint)? name,
  }) => progress.withDocument(id, target, cancel, (
    book,
    target,
    document,
    key,
  ) async {
    final local = await store.load(id);
    if (expected != null &&
        (expected.key != key ||
            expected.localStamp != local.stamp ||
            expected.bookStamp != book.stamp)) {
      throw ProgressFailure.changed;
    }
    final points = <ProgressPoint>{};
    for (final locator in local.locators) {
      cancel.check();
      points.add(await document.local(locator));
    }
    final digest = document.source.sha256;
    final other = await remote.readBookmarks(target, digest, cancel);
    final saved = other?.points ?? <ProgressPoint>{};
    final additions = <ProgressPoint, ReadingLocator>{};
    for (final point in saved.difference(points)) {
      cancel.check();
      additions[point] = await document.resolve(point);
    }
    final preview = (
      key: key,
      bookStamp: book.stamp,
      localStamp: local.stamp,
      etag: other?.etag,
      upload: points.difference(saved).length,
      download: additions.length,
    );
    if (expected != null && expected != preview) throw ProgressFailure.changed;
    Future<void> verifyLocal() async {
      if ((await progress.store.load(id, target.root)).stamp != book.stamp ||
          (await store.load(id)).stamp != local.stamp) {
        throw ProgressFailure.changed;
      }
      cancel.check();
    }

    await verifyLocal();
    if (expected == null) return preview;

    // 先条件写入并回读并集。传输中断后只重新比较，不自动重发。
    if (preview.upload > 0) {
      final union = points.union(saved);
      try {
        await remote.writeBookmarks(target, digest, union, other?.etag, cancel);
      } on ProgressFailure catch (error) {
        if (error != ProgressFailure.network &&
            error != ProgressFailure.unavailable) {
          rethrow;
        }
      }
      cancel.check();
      final confirmed = await remote.readBookmarks(target, digest, cancel);
      if (confirmed == null ||
          confirmed.points.length != union.length ||
          !confirmed.points.containsAll(union)) {
        throw ProgressFailure.changed;
      }
    }
    if (additions.isEmpty && preview.upload > 0) await verifyLocal();
    if (additions.isNotEmpty) {
      cancel.check();
      await store.append(book, target.root, local.stamp, {
        for (final e in additions.entries) e.value: name!(e.key),
      }, cancel);
    }
    return preview;
  });
}
