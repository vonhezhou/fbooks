abstract interface class SearchScopeRepository {
  Future<Set<String>?> load();
  Future<void> save(Set<String> sourceIds);
}
