import 'package:fbooks/domain/reading/text_reading_preferences.dart';

abstract interface class TextReadingPreferencesRepository {
  Future<TextReadingPreferences> load();

  Future<void> save(TextReadingPreferences preferences);
}

abstract interface class TextReadingOverrideRepository {
  Future<TextReadingPreferences?> load(String publicationId);
  Future<void> save(String publicationId, TextReadingPreferences preferences);
  Future<void> clear(String publicationId);
}
