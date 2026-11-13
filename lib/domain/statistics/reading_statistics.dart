class ReadingStatisticsPreferences {
  const ReadingStatisticsPreferences({this.idleMinutes = 5});
  final int idleMinutes;
}

abstract interface class ReadingStatisticsPreferencesRepository {
  Future<ReadingStatisticsPreferences> load();
  Future<void> save(ReadingStatisticsPreferences value);
}

class ReadingSessionRecord {
  const ReadingSessionRecord({
    required this.id,
    required this.publicationId,
    required this.generation,
    required this.startedAt,
    required this.updatedAt,
    required this.durationMs,
    required this.pagesRead,
    this.pageIndex,
    this.pageCount,
  });
  final String id;
  final String publicationId;
  final int generation;
  final DateTime startedAt;
  final DateTime updatedAt;
  final int durationMs;
  // 同一页再次阅读计为新的页次，快速跳过的页面不计。
  final int pagesRead;
  final int? pageIndex;
  final int? pageCount;

  Duration? get estimatedRemaining {
    if (pagesRead < 3 || pageCount == null || pageIndex == null) return null;
    final remaining = (pageCount! - pageIndex! - 1).clamp(0, pageCount!);
    return Duration(milliseconds: (durationMs / pagesRead * remaining).round());
  }
}

abstract interface class ReadingStatisticsRepository {
  Future<int> generation();
  Stream<int> watchGeneration();
  Future<bool> save(ReadingSessionRecord value);
  Stream<List<ReadingSessionRecord>> watchSessions();
  Future<void> clear();
}
