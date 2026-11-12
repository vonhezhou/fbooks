import 'package:fbooks/domain/reading/reading_mode.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesComicReadingPreferencesRepository
    implements ComicReadingPreferencesRepository {
  static const _modeKey = 'comic-reading-mode';
  static const _doublePageKey = 'comic-double-page';

  @override
  Future<ComicReadingPreferences> load() async {
    final preferences = await SharedPreferences.getInstance();
    final modeName = preferences.getString(_modeKey);
    return ComicReadingPreferences(
      mode: ComicReadingMode.values.firstWhere(
        (mode) => mode.name == modeName,
        orElse: () => ComicReadingMode.leftToRight,
      ),
      readingMode: ReadingMode.values
          .where(
            (mode) => mode.name == preferences.getString('comic-reading-style'),
          )
          .firstOrNull,
      doublePage: preferences.getBool(_doublePageKey) ?? false,
      pageGap: (preferences.getDouble('comic-page-gap') ?? 8).clamp(0, 32),
      background: ComicReaderBackground.values.firstWhere(
        (value) => value.name == preferences.getString('comic-background'),
        orElse: () => ComicReaderBackground.black,
      ),
    );
  }

  @override
  Future<void> save(ComicReadingPreferences preferences) async {
    final storage = await SharedPreferences.getInstance();
    await storage.setString(
      'comic-reading-style',
      preferences.readingMode.name,
    );
    await storage.setString(_modeKey, preferences.mode.name);
    await storage.setBool(_doublePageKey, preferences.doublePage);
    await storage.setDouble('comic-page-gap', preferences.pageGap);
    await storage.setString('comic-background', preferences.background.name);
  }
}
