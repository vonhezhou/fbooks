import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesReaderDisplayPreferencesRepository
    implements ReaderDisplayPreferencesRepository {
  static const _showTimeKey = 'reader-show-time-in-fullscreen';

  @override
  Future<ReaderDisplayPreferences> load() async {
    final storage = await SharedPreferences.getInstance();
    return ReaderDisplayPreferences(
      showTimeInFullscreen: storage.getBool(_showTimeKey) ?? false,
    );
  }

  @override
  Future<void> save(ReaderDisplayPreferences preferences) async {
    final storage = await SharedPreferences.getInstance();
    await storage.setBool(_showTimeKey, preferences.showTimeInFullscreen);
  }
}
