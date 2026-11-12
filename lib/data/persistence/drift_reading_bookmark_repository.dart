import 'package:drift/drift.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';

class DriftReadingBookmarkRepository implements ReadingBookmarkRepository {
  DriftReadingBookmarkRepository(this._database);
  final LocalDatabase _database;

  @override
  Future<List<ReadingBookmark>> list(PublicationId publicationId) async {
    final rows =
        await (_database.select(_database.storedReadingBookmarks)
              ..where((row) => row.publicationId.equals(publicationId))
              ..orderBy([
                (row) => OrderingTerm.desc(row.createdAt),
                (row) => OrderingTerm.asc(row.id),
              ]))
            .get();
    return [
      for (final row in rows)
        ReadingBookmark(
          id: row.id,
          publicationId: row.publicationId,
          name: row.name,
          locator: ReadingLocatorCodec.decode(
            type: row.locatorType,
            value: row.locatorValue,
          ),
          createdAt: row.createdAt,
        ),
    ];
  }

  @override
  Future<void> add(ReadingBookmark bookmark) async {
    final locator = ReadingLocatorCodec.encode(bookmark.locator);
    await _database
        .into(_database.storedReadingBookmarks)
        .insert(
          StoredReadingBookmarksCompanion.insert(
            id: bookmark.id,
            publicationId: bookmark.publicationId,
            name: _name(bookmark.name),
            locatorType: locator.type,
            locatorValue: locator.value,
            createdAt: bookmark.createdAt,
          ),
        );
  }

  @override
  Future<void> rename(
    PublicationId publicationId,
    String id,
    String name,
  ) async {
    await (_database.update(_database.storedReadingBookmarks)..where(
          (row) => row.id.equals(id) & row.publicationId.equals(publicationId),
        ))
        .write(StoredReadingBookmarksCompanion(name: Value(_name(name))));
  }

  @override
  Future<void> delete(PublicationId publicationId, String id) async {
    await (_database.delete(_database.storedReadingBookmarks)..where(
          (row) => row.id.equals(id) & row.publicationId.equals(publicationId),
        ))
        .go();
  }

  String _name(String value) {
    final result = value.trim();
    if (result.isEmpty) throw ArgumentError.value(value, 'name');
    return result;
  }
}
