import 'package:fbooks/data/preferences/shared_preferences_pdf_reading_preferences_repository.dart';
import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('round-trips every supported reader background', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = SharedPreferencesPdfReadingPreferencesRepository();
    for (final background in PdfReaderBackground.values) {
      final original = const PdfReadingPreferences();
      await repository.save(original.copyWith(background: background));
      expect((await repository.load()).background, background);
    }
  });

  final repository = SharedPreferencesPdfReadingPreferencesRepository();

  test(
    'keeps existing PDF defaults when no preferences have been stored',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await repository.load();
      expect(preferences.fit, PdfPageFit.page);
      expect(preferences.direction, PdfScrollDirection.vertical);
      expect(preferences.pageGap, 8);
      expect(preferences.invertColors, isFalse);
      expect(preferences.doublePage, isFalse);
    },
  );

  test(
    'round-trips PDF preferences independently of text and comics',
    () async {
      SharedPreferences.setMockInitialValues({
        'comic-reading-mode': 'rightToLeft',
      });
      await repository.save(
        const PdfReadingPreferences(
          fit: PdfPageFit.width,
          direction: PdfScrollDirection.horizontal,
          background: PdfReaderBackground.sepia,
          pageGap: 24,
          pageShadow: false,
          invertColors: true,
          doublePage: true,
        ),
      );
      final preferences = await repository.load();
      expect(preferences.fit, PdfPageFit.width);
      expect(preferences.direction, PdfScrollDirection.horizontal);
      expect(preferences.background, PdfReaderBackground.sepia);
      expect(preferences.pageGap, 24);
      expect(preferences.pageShadow, isFalse);
      expect(preferences.invertColors, isTrue);
      expect(preferences.doublePage, isTrue);
      expect(
        (await SharedPreferences.getInstance()).getString('comic-reading-mode'),
        'rightToLeft',
      );
    },
  );

  test('handles unknown enum values and bounds stored page spacing', () async {
    SharedPreferences.setMockInitialValues({
      'pdf-page-fit': 'unknown',
      'pdf-scroll-direction': 'unknown',
      'pdf-background': 'unknown',
      'pdf-page-gap': 999.0,
    });
    final preferences = await repository.load();
    expect(preferences.fit, PdfPageFit.page);
    expect(preferences.direction, PdfScrollDirection.vertical);
    expect(preferences.background, PdfReaderBackground.gray);
    expect(preferences.pageGap, 32);
  });
}
