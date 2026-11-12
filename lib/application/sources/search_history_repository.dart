abstract interface class SearchHistoryRepository {
  Future<List<String>> load();
  Future<void> record(String query);
  Future<void> clear();
}
