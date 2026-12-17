import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/application/webdav/highlight_sync.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';

class WebdavHighlightStore implements HighlightStore {
  WebdavHighlightStore(this.db, this.books)
    : annotations = DriftReadingAnnotationRepository(db);
  final LocalDatabase db;
  final ProgressStore books;
  final DriftReadingAnnotationRepository annotations;

  @override
  Future<LocalHighlights> load(String id) async {
    final rows = await annotations.list(id);
    // 本机并发检查包含笔记，避免改色时写回旧笔记。摘要也不离开本机。
    final stamp = sha256
        .convert(
          utf8.encode(
            jsonEncode(
              rows.map((row) {
                final locator = ReadingLocatorCodec.encode(row.locator);
                return [
                  row.id,
                  locator.type,
                  locator.value,
                  row.color.name,
                  row.note,
                  row.quote,
                  row.anchorProof,
                  row.updatedAt.microsecondsSinceEpoch,
                ];
              }).toList(),
            ),
          ),
        )
        .toString();
    return (stamp: stamp, rows: rows);
  }

  @override
  Future<void> save(
    LocalProgress book,
    Uri root,
    String stamp,
    List<ReadingAnnotation> changes,
    MansouImportCancellation cancel,
  ) => db.transaction(() async {
    final id = book.book.id;
    if ((await books.load(id, root)).stamp != book.stamp ||
        (await load(id)).stamp != stamp) {
      throw ProgressFailure.changed;
    }
    for (final row in changes) {
      cancel.check();
      if (row.publicationId != id) throw ProgressFailure.invalid;
      await annotations.save(row);
    }
    if ((await books.load(id, root)).stamp != book.stamp) {
      throw ProgressFailure.changed;
    }
    cancel.check();
  });
}
