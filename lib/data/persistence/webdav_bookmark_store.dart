import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/webdav/bookmark_sync.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/data/persistence/drift_reading_bookmark_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:uuid/uuid.dart';

class WebdavBookmarkStore implements BookmarkSyncStore {
  WebdavBookmarkStore(this.db, this.books)
    : bookmarks = DriftReadingBookmarkRepository(db);
  final LocalDatabase db;
  final ProgressStore books;
  final DriftReadingBookmarkRepository bookmarks;

  @override
  Future<LocalBookmarks> load(String id) async {
    final rows = await bookmarks.list(id);
    final stamp = sha256
        .convert(
          utf8.encode(
            jsonEncode(
              rows.map((row) {
                final locator = ReadingLocatorCodec.encode(row.locator);
                return [row.id, locator.type, locator.value];
              }).toList(),
            ),
          ),
        )
        .toString();
    return (stamp: stamp, locators: [for (final row in rows) row.locator]);
  }

  @override
  Future<void> append(
    LocalProgress book,
    Uri root,
    String stamp,
    Map<ReadingLocator, String> additions,
    MansouImportCancellation cancel,
  ) => db.transaction(() async {
    final id = book.book.id;
    if ((await books.load(id, root)).stamp != book.stamp ||
        (await load(id)).stamp != stamp) {
      throw ProgressFailure.changed;
    }
    for (final e in additions.entries) {
      cancel.check();
      await bookmarks.add(
        ReadingBookmark(
          id: const Uuid().v4(),
          publicationId: id,
          name: e.value,
          locator: e.key,
          createdAt: DateTime.now(),
        ),
      );
    }
    if ((await books.load(id, root)).stamp != book.stamp) {
      throw ProgressFailure.changed;
    }
    cancel.check();
  });
}
