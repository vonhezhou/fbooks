abstract interface class ReadingPreferenceOverrideRepository<T> {
  Future<T?> load(String publicationId);
  Future<void> save(String publicationId, T preferences);
}
