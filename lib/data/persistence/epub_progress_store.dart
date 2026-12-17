import 'dart:convert';

import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/webdav/webdav_progress.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EpubProgressStore implements ProgressStore {
  EpubProgressStore(this.db, this.hasReaders);
  final LocalDatabase db;
  final bool Function(String) hasReaders;

  @override
  Future<LocalProgress> load(String id, Uri root) => db.transaction(() async {
    final sources = await DriftLibrarySourceRepository(db).listSources();
    for (final source in sources) {
      final uri = source.endpoint;
      if (source.kind != LibrarySourceKind.webdav ||
          uri == null ||
          uri.origin != root.origin) {
        continue;
      }
      final path = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
      if (root.path.startsWith(path) || path.startsWith(root.path)) {
        throw ProgressFailure.directory;
      }
    }
    final book = await DriftPublicationRepository(db).findById(id);
    if (book == null) throw ProgressFailure.changed;
    final versions = DriftPublicationVersionRepository(db);
    final head = await versions.head(id);
    String? activeDigest;
    if (head != null) {
      activeDigest = (await versions.list(id))
          .where((version) => version.id == head.versionId)
          .firstOrNull
          ?.sha256;
      if (activeDigest == null) throw ProgressFailure.changed;
    }
    final progress = await DriftReadingProgressRepository(db).load(id);
    final locator = progress == null
        ? null
        : ReadingLocatorCodec.encode(progress.locator);
    final stamp = jsonEncode([
      book.source.id,
      book.format.name,
      head?.versionId,
      head?.generation,
      activeDigest,
      for (final asset in book.assets)
        [asset.id, asset.kind.name, asset.location.toString()],
      locator?.type,
      locator?.value,
      progress?.updatedAt.toIso8601String(),
      progress?.progression,
    ]);
    if (hasReaders(id)) throw ProgressFailure.busy;
    return (
      book: book,
      progress: progress,
      stamp: stamp,
      activeDigest: activeDigest,
    );
  });

  @override
  Future<void> save(
    LocalProgress expected,
    Uri root,
    AnnotationSourceIdentity source,
    ReadingProgress progress,
  ) => db.transaction(() async {
    final id = expected.book.id;
    if ((await load(id, root)).stamp != expected.stamp) {
      throw ProgressFailure.changed;
    }
    await DriftReadingProgressRepository(db)
        .forSource(id, () async => source)
        .save(progress);
    if (hasReaders(id)) throw ProgressFailure.busy;
  });

  // 偏好缓存在平台写入前就已更新，且跨仓储实例共享。失败后须先从平台重读。
  static final _unconfirmed = <String>{};

  @override
  Future<ProgressPoint?> baseline(String key, {bool refresh = false}) async {
    final Object? saved;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (refresh || _unconfirmed.contains(key)) {
        await prefs.reload();
        _unconfirmed.remove(key);
      }
      saved = prefs.get('epub.sync.v1.$key');
    } on Exception {
      throw ProgressFailure.baseline;
    }
    if (saved == null) return null;
    if (saved is! String) throw ProgressFailure.corruptBaseline;
    return decodeProgressPoint(
      saved,
      malformed: ProgressFailure.corruptBaseline,
    );
  }

  @override
  Future<void> confirm(String key, ProgressPoint point) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (await prefs.setString(
        'epub.sync.v1.$key',
        encodeProgressPoint(point),
      )) {
        return;
      }
    } on Exception {
      // 平台异常与返回 false 都无法确认本机记录已保存。
    }
    _unconfirmed.add(key);
    throw ProgressFailure.baseline;
  }
}
