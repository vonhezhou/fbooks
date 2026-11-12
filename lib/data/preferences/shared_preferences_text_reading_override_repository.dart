import 'package:fbooks/data/preferences/text_reading_preferences_codec.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/domain/reading/text_reading_preferences_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesTextReadingOverrideRepository
    implements TextReadingOverrideRepository {
  String _key(String id) => 'text-book-preferences.$id';

  @override
  Future<TextReadingPreferences?> load(String publicationId) async {
    final encoded = (await SharedPreferences.getInstance()).getString(
      _key(publicationId),
    );
    return encoded == null ? null : decodeTextReadingPreferences(encoded);
  }

  @override
  Future<void> save(
    String publicationId,
    TextReadingPreferences preferences,
  ) async {
    if (!await (await SharedPreferences.getInstance()).setString(
      _key(publicationId),
      encodeTextReadingPreferences(preferences),
    )) {
      throw StateError('Could not save book preferences');
    }
  }

  @override
  Future<void> clear(String publicationId) async {
    if (!await (await SharedPreferences.getInstance()).remove(
      _key(publicationId),
    )) {
      throw StateError('Could not clear book preferences');
    }
  }
}
