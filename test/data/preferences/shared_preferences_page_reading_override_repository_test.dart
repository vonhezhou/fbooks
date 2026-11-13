import 'dart:convert';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/data/backup/backup_preferences.dart';
import 'package:fbooks/data/preferences/shared_preferences_page_reading_override_repository.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences.dart';
import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';
import 'package:fbooks/domain/reading/reading_mode.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('book snapshots survive a new container and isolate books from global preferences', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final globalComic = await container.read(
      comicReadingPreferencesProvider.future,
    );
    final globalPdf = await container.read(
      pdfReadingPreferencesProvider.future,
    );
    expect(
      (await container.read(
        effectiveComicReadingPreferencesProvider('a').future,
      )).mode,
      globalComic.mode,
    );
    await container
        .read(comicReadingOverrideRepositoryProvider)
        .save(
          'a',
          const ComicReadingPreferences(
            mode: ComicReadingMode.rightToLeft,
            readingMode: ReadingMode.horizontalScroll,
            doublePage: true,
            pageGap: 12,
            background: ComicReaderBackground.sepia,
          ),
        );
    container.invalidate(comicReadingOverrideProvider('a'));
    await container
        .read(pdfReadingOverrideRepositoryProvider)
        .save(
          'b',
          const PdfReadingPreferences(
            fit: PdfPageFit.width,
            invertColors: true,
            doublePage: true,
            pageGap: 4,
          ),
        );
    container.invalidate(pdfReadingOverrideProvider('b'));
    final reopened = ProviderContainer();
    addTearDown(reopened.dispose);
    final comic = await reopened.read(
      effectiveComicReadingPreferencesProvider('a').future,
    );
    expect(comic.mode, ComicReadingMode.rightToLeft);
    expect(comic.readingMode, ReadingMode.horizontalScroll);
    expect(comic.doublePage, true);
    expect(comic.pageGap, 12);
    expect(
      (await reopened.read(
        effectiveComicReadingPreferencesProvider('other').future,
      )).mode,
      globalComic.mode,
    );
    expect(
      (await reopened.read(effectivePdfReadingPreferencesProvider('b').future))
          .invertColors,
      true,
    );
    expect(
      (await reopened.read(
        effectivePdfReadingPreferencesProvider('other').future,
      )).invertColors,
      globalPdf.invertColors,
    );
    final incoming = readBackupPreferences(
      await SharedPreferences.getInstance(),
    );
    expect(validateBackupPreferences(incoming), incoming);
    expect(
      selectBackupPreferences(incoming, {}, {'a'}, {}),
      contains('pdf-book-preferences.b'),
    );
    expect(
      selectBackupPreferences(incoming, {}, {'a'}, {}),
      isNot(contains('comic-book-preferences.a')),
    );
  });
  test(
    'corrupt snapshots and invalid saves preserve existing settings',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final repo = container.read(comicReadingOverrideRepositoryProvider);
      await repo.save('a', const ComicReadingPreferences(pageGap: 10));
      await expectLater(
        repo.save('a', const ComicReadingPreferences(pageGap: -1)),
        throwsFormatException,
      );
      expect((await repo.load('a'))!.pageGap, 10);
      final valid = jsonDecode(
        encodePdfBookPreferences(const PdfReadingPreferences()),
      ) as Map<String, dynamic>;
      for (final changed in [
        {'version': 2},
        {'pageGap': 33},
        {'fit': 'unknown'},
        {'invertColors': 'true'},
      ]) {
        final encoded = jsonEncode({...valid, ...changed});
        expect(
          () => validateBackupPreferences({'pdf-book-preferences.a': encoded}),
          throwsA(anything),
        );
      }
      await (await SharedPreferences.getInstance()).setString(
        'comic-book-preferences.a',
        '{}',
      );
      await expectLater(repo.load('a'), throwsFormatException);
    },
  );
}
