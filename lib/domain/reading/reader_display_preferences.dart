class ReaderDisplayPreferences {
  const ReaderDisplayPreferences({this.showTimeInFullscreen = false});

  final bool showTimeInFullscreen;
}

abstract interface class ReaderDisplayPreferencesRepository {
  Future<ReaderDisplayPreferences> load();
  Future<void> save(ReaderDisplayPreferences preferences);
}
