import 'package:drift/drift.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/statistics/reading_statistics.dart';

class DriftReadingStatisticsRepository implements ReadingStatisticsRepository {
  DriftReadingStatisticsRepository(this.database);
  final LocalDatabase database;
  @override
  Future<int> generation() async =>
      (await (database.select(
        database.storedReadingStatisticsStates,
      )..where((row) => row.id.equals(0))).getSingleOrNull())?.generation ??
      0;
  @override
  Stream<int> watchGeneration() =>
      (database.select(database.storedReadingStatisticsStates)
            ..where((row) => row.id.equals(0)))
          .watchSingleOrNull()
          .map((row) => row?.generation ?? 0)
          .distinct();
  @override
  Future<bool> save(
    ReadingSessionRecord value,
  ) => database.transaction(() async {
    if (value.generation != await generation()) return false;
    if (value.durationMs < 0 || value.pagesRead < 0) {
      throw ArgumentError('Invalid reading counters');
    }
    final book = await (database.select(
      database.storedPublications,
    )..where((row) => row.id.equals(value.publicationId))).getSingleOrNull();
    if (book == null) return false;
    final existing = await (database.select(
      database.storedReadingSessions,
    )..where((row) => row.id.equals(value.id))).getSingleOrNull();
    if (existing != null &&
        (existing.publicationId != value.publicationId ||
            existing.generation != value.generation)) {
      throw StateError('Reading session identity changed');
    }
    if (existing != null && existing.durationMs > value.durationMs) return true;
    await database
        .into(database.storedReadingSessions)
        .insertOnConflictUpdate(
          StoredReadingSessionsCompanion.insert(
            id: value.id,
            publicationId: value.publicationId,
            generation: value.generation,
            startedAt: existing?.startedAt ?? value.startedAt,
            updatedAt: value.updatedAt,
            durationMs: value.durationMs,
            pagesRead: value.pagesRead,
            pageIndex: Value(value.pageIndex),
            pageCount: Value(value.pageCount),
          ),
        );
    return true;
  });
  @override
  Stream<List<ReadingSessionRecord>> watchSessions() =>
      (database.select(
        database.storedReadingSessions,
      )..orderBy([(row) => OrderingTerm.desc(row.updatedAt)])).watch().map(
        (rows) => [
          for (final row in rows)
            ReadingSessionRecord(
              id: row.id,
              publicationId: row.publicationId,
              generation: row.generation,
              startedAt: row.startedAt,
              updatedAt: row.updatedAt,
              durationMs: row.durationMs,
              pagesRead: row.pagesRead,
              pageIndex: row.pageIndex,
              pageCount: row.pageCount,
            ),
        ],
      );
  @override
  Future<void> clear() => database.transaction(() async {
    final next = await generation() + 1;
    await database
        .into(database.storedReadingStatisticsStates)
        .insertOnConflictUpdate(
          StoredReadingStatisticsStatesCompanion.insert(
            id: const Value(0),
            generation: next,
          ),
        );
    await database.delete(database.storedReadingSessions).go();
  });
}
