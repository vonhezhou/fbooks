import 'package:fbooks/data/preferences/shared_preferences_comic_reading_preferences_repository.dart';
import 'package:fbooks/data/preferences/shared_preferences_pdf_reading_preferences_repository.dart';
import 'package:fbooks/data/preferences/shared_preferences_text_reading_preferences_repository.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences.dart';
import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';
import 'package:fbooks/domain/reading/reading_mode.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'maps legacy modes and preserves defaults and comic direction',
    () async {
      final comic = SharedPreferencesComicReadingPreferencesRepository();
      final text = SharedPreferencesTextReadingPreferencesRepository();
      final pdf = SharedPreferencesPdfReadingPreferencesRepository();
      SharedPreferences.setMockInitialValues({});
      expect((await comic.load()).readingMode, ReadingMode.paperCurl);
      expect((await text.load()).readingMode, ReadingMode.paperCurl);
      expect((await pdf.load()).readingMode, ReadingMode.verticalScroll);
      for (final name in [
        'leftToRight',
        'rightToLeft',
        'vertical',
        'unknown',
      ]) {
        SharedPreferences.setMockInitialValues({'comic-reading-mode': name});
        final preferences = await comic.load();
        expect(
          preferences.readingMode,
          name == 'vertical'
              ? ReadingMode.verticalScroll
              : ReadingMode.paperCurl,
        );
        expect(
          preferences.mode == ComicReadingMode.rightToLeft,
          name == 'rightToLeft',
        );
      }
      SharedPreferences.setMockInitialValues({
        'text-reading-mode': 'scroll',
        'pdf-scroll-direction': 'horizontal',
        'pdf-reading-style': 'unknown',
        'comic-reading-style': 'unknown',
      });
      expect((await text.load()).readingMode, ReadingMode.verticalScroll);
      expect((await pdf.load()).readingMode, ReadingMode.horizontalScroll);
      expect((await comic.load()).readingMode, ReadingMode.paperCurl);
    },
  );

  for (final mode in ReadingMode.values) {
    test('round-trips $mode independently for every format', () async {
      SharedPreferences.setMockInitialValues({});
      final comic = SharedPreferencesComicReadingPreferencesRepository();
      final text = SharedPreferencesTextReadingPreferencesRepository();
      final pdf = SharedPreferencesPdfReadingPreferencesRepository();
      await comic.save(
        const ComicReadingPreferences(
          mode: ComicReadingMode.rightToLeft,
          doublePage: true,
        ).copyWith(readingMode: mode),
      );
      await text.save(
        const TextReadingPreferences(doublePage: true)
            .copyWith(readingMode: mode),
      );
      await pdf.save(
        const PdfReadingPreferences(doublePage: true)
            .copyWith(readingMode: mode),
      );
      final a = await comic.load();
      final b = await text.load();
      final c = await pdf.load();
      expect(a.readingMode, mode);
      expect(a.mode, ComicReadingMode.rightToLeft);
      expect(b.readingMode, mode);
      expect(c.readingMode, mode);
      expect(a.usesDoublePage, mode != ReadingMode.verticalScroll);
      expect(b.usesDoublePage, mode != ReadingMode.verticalScroll);
      expect(c.doublePage, isTrue);
      expect(a.copyWith(pageGap: 12).readingMode, mode);
      expect(b.copyWith(fontSize: 22).readingMode, mode);
      expect(c.copyWith(pageGap: 12).readingMode, mode);
    });
  }
}
