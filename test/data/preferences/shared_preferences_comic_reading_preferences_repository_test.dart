import 'package:fbooks/data/preferences/shared_preferences_comic_reading_preferences_repository.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('round-trips every supported reader background', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = SharedPreferencesComicReadingPreferencesRepository();
    for (final background in ComicReaderBackground.values) {
      final original = ComicReadingPreferences.defaults;
      await repository.save(original.copyWith(background: background));
      expect((await repository.load()).background, background);
    }
  });

  final repository = SharedPreferencesComicReadingPreferencesRepository();

  test(
    'loads older comic settings with default background and spacing',
    () async {
      SharedPreferences.setMockInitialValues({
        'comic-reading-mode': 'rightToLeft',
        'comic-double-page': true,
      });
      final preferences = await repository.load();
      expect(preferences.mode, ComicReadingMode.rightToLeft);
      expect(preferences.doublePage, isTrue);
      expect(preferences.background, ComicReaderBackground.black);
      expect(preferences.pageGap, 8);
    },
  );

  test(
    'saves background and spacing without changing direction and spread',
    () async {
      SharedPreferences.setMockInitialValues({});
      const original = ComicReadingPreferences(
        mode: ComicReadingMode.vertical,
        doublePage: true,
      );
      await repository.save(
        original.copyWith(background: ComicReaderBackground.sepia, pageGap: 20),
      );
      final preferences = await repository.load();
      expect(preferences.mode, original.mode);
      expect(preferences.doublePage, original.doublePage);
      expect(preferences.background, ComicReaderBackground.sepia);
      expect(preferences.pageGap, 20);
      expect(preferences.usesDoublePage, isFalse);
    },
  );
}
