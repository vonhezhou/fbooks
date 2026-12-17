import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:uuid/uuid.dart';

typedef HighlightPart = ({int chapter, String revision, int start, int end});

/// 传输对象不持有章节路径、批注 ID、摘录、笔记或原文证明。
class HighlightRange {
  HighlightRange(Iterable<HighlightPart> values)
    : parts = List.unmodifiable(values) {
    if (parts.isEmpty) throw ProgressFailure.invalid;
    var previous = -1;
    for (final part in parts) {
      if (part.chapter <= previous ||
          part.start < 0 ||
          part.end <= part.start ||
          part.revision.isEmpty ||
          part.revision.length > 128) {
        throw ProgressFailure.invalid;
      }
      previous = part.chapter;
    }
  }
  final List<HighlightPart> parts;

  @override
  bool operator ==(Object other) =>
      other is HighlightRange &&
      parts.length == other.parts.length &&
      parts.indexed.every((e) => e.$2 == other.parts[e.$1]);
  @override
  int get hashCode => Object.hashAll(parts);
}

typedef Highlights = Map<HighlightRange, AnnotationColor>;
typedef RemoteHighlights = ({String etag, Highlights values});
typedef LocalHighlights = ({String stamp, List<ReadingAnnotation> rows});
typedef HighlightPreview = ({
  String key,
  String bookStamp,
  String localStamp,
  String? etag,
  int upload,
  int download,
  int conflicts,
});

enum HighlightChoice { keepLocal, keepRemote }

abstract interface class HighlightRemote {
  Future<RemoteHighlights?> readHighlights(
    ProgressTarget target,
    String digest,
    MansouImportCancellation cancel,
  );
  Future<void> writeHighlights(
    ProgressTarget target,
    String digest,
    Highlights values,
    String? etag,
    MansouImportCancellation cancel,
  );
}

abstract interface class HighlightStore {
  Future<LocalHighlights> load(String id);
  Future<void> save(
    LocalProgress book,
    Uri root,
    String stamp,
    List<ReadingAnnotation> changes,
    MansouImportCancellation cancel,
  );
}

class HighlightSync {
  HighlightSync(this.progress, this.store, this.remote, this.codec);
  final EpubProgressSync progress;
  final HighlightStore store;
  final HighlightRemote remote;
  final AnnotationAnchorProofCodec codec;

  Future<HighlightPreview> inspect(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel,
  ) => _run(id, target, cancel);

  Future<void> merge(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel,
    HighlightPreview preview, {
    HighlightChoice? choice,
  }) async {
    await _run(id, target, cancel, expected: preview, choice: choice);
  }

  Future<HighlightPreview> _run(
    String id,
    ProgressTarget target,
    MansouImportCancellation cancel, {
    HighlightPreview? expected,
    HighlightChoice? choice,
  }) => progress.withDocument(id, target, cancel, (
    book,
    target,
    document,
    key,
  ) async {
    final resolver = AnnotationResolver(
      reader: document.evidenceReader,
      codec: codec,
    );
    final local = await store.load(id);
    if (expected != null &&
        (expected.key != key ||
            expected.localStamp != local.stamp ||
            expected.bookStamp != book.stamp)) {
      throw ProgressFailure.changed;
    }
    final originals = <HighlightRange, List<ReadingAnnotation>>{};
    final here = <HighlightRange, AnnotationColor>{};
    for (final row in local.rows) {
      cancel.check();
      final valid = await resolver.resolve(
        row,
        isCancelled: () => cancel.isCancelled,
      );
      if (!valid.isValid) throw ProgressFailure.unsupported;
      final range = HighlightRange(
        row.locator.textSegments.map((segment) {
          final r = segment.textRange!;
          return (
            chapter: segment.chapterIndex,
            revision: r.revision,
            start: r.start,
            end: r.end,
          );
        }),
      );
      // 同一端同一范围有不同颜色时，没有唯一的合并依据。
      if (here.containsKey(range) && here[range] != row.color) {
        throw ProgressFailure.unsupported;
      }
      here[range] = row.color;
      (originals[range] ??= []).add(row);
    }

    final digest = document.source.sha256;
    final other = await remote.readHighlights(target, digest, cancel);
    final there = other?.values ?? <HighlightRange, AnnotationColor>{};
    final now = DateTime.now();
    final changes = <ReadingAnnotation>[];
    var download = 0, conflicts = 0;
    // 限制小体积远端文件诱发的本地正文展开量。
    var remaining = 1024 * 1024;
    for (final entry in there.entries) {
      cancel.check();
      final range = entry.key;
      final rows = originals[range];
      if (rows != null) {
        if (here[range] != entry.value) {
          conflicts++;
          if (choice == HighlightChoice.keepRemote) {
            changes.addAll(
              rows.map(
                (row) => row.edit(
                  color: entry.value,
                  note: row.note,
                  updatedAt: now,
                ),
              ),
            );
          }
        }
        continue;
      }
      for (final part in range.parts) {
        remaining -= part.end - part.start;
        if (remaining < 0) throw ProgressFailure.invalid;
      }
      final parts = [
        for (final part in range.parts)
          document.highlightLocator(
            part.chapter,
            part.revision,
            part.start,
            part.end,
          ),
      ];
      final ReadingLocator locator;
      try {
        locator = parts.length == 1
            ? parts.single
            : TextMultiChapterLocator(parts);
      } on ArgumentError {
        throw ProgressFailure.invalid;
      }
      final proof = await resolver.capture(
        publicationId: id,
        locator: locator,
        isCancelled: () => cancel.isCancelled,
      );
      if (proof == null) throw ProgressFailure.invalid;
      download++;
      if (expected != null) {
        changes.add(
          ReadingAnnotation(
            id: const Uuid().v4(),
            publicationId: id,
            locator: locator,
            quote: proof.quote,
            anchorProof: proof.anchorProof,
            note: '',
            color: entry.value,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    }
    final preview = (
      key: key,
      bookStamp: book.stamp,
      localStamp: local.stamp,
      etag: other?.etag,
      upload: here.keys.where((r) => !there.containsKey(r)).length,
      download: download,
      conflicts: conflicts,
    );
    Future<void> verify() async {
      cancel.check();
      if ((await progress.store.load(id, target.root)).stamp != book.stamp ||
          (await store.load(id)).stamp != local.stamp) {
        throw ProgressFailure.changed;
      }
      cancel.check();
    }

    await verify();
    if (expected == null) return preview;
    if (expected != preview || (conflicts > 0) != (choice != null)) {
      throw ProgressFailure.changed;
    }

    if (preview.upload > 0 || choice == HighlightChoice.keepLocal) {
      final union = choice == HighlightChoice.keepRemote
          ? {...here, ...there}
          : {...there, ...here};
      try {
        await remote.writeHighlights(
          target,
          digest,
          union,
          other?.etag,
          cancel,
        );
      } on ProgressFailure catch (e) {
        if (e != ProgressFailure.network && e != ProgressFailure.unavailable) {
          rethrow;
        }
      }
      cancel.check();
      final confirmed = await remote.readHighlights(target, digest, cancel);
      if (confirmed == null ||
          confirmed.values.length != union.length ||
          union.entries.any((e) => confirmed.values[e.key] != e.value)) {
        throw ProgressFailure.changed;
      }
      if (changes.isEmpty) await verify();
    }
    if (changes.isNotEmpty) {
      await store.save(book, target.root, local.stamp, changes, cancel);
    }
    return preview;
  });
}
