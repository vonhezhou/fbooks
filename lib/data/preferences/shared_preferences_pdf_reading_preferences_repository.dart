import 'package:fbooks/domain/reading/reading_mode.dart';
import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesPdfReadingPreferencesRepository
    implements PdfReadingPreferencesRepository {
  @override
  Future<PdfReadingPreferences> load() async {
    final storage = await SharedPreferences.getInstance();
    return PdfReadingPreferences(
      readingMode: ReadingMode.values
          .where((mode) => mode.name == storage.getString('pdf-reading-style'))
          .firstOrNull,
      doublePage: storage.getBool('pdf-double-page') ?? false,
      fit: PdfPageFit.values.firstWhere(
        (value) => value.name == storage.getString('pdf-page-fit'),
        orElse: () => PdfPageFit.page,
      ),
      direction: PdfScrollDirection.values.firstWhere(
        (value) => value.name == storage.getString('pdf-scroll-direction'),
        orElse: () => PdfScrollDirection.vertical,
      ),
      background: PdfReaderBackground.values.firstWhere(
        (value) => value.name == storage.getString('pdf-background'),
        orElse: () => PdfReaderBackground.gray,
      ),
      pageGap: (storage.getDouble('pdf-page-gap') ?? 8).clamp(0, 32),
      pageShadow: storage.getBool('pdf-page-shadow') ?? true,
      invertColors: storage.getBool('pdf-invert-colors') ?? false,
    );
  }

  @override
  Future<void> save(PdfReadingPreferences preferences) async {
    final storage = await SharedPreferences.getInstance();
    await storage.setString('pdf-reading-style', preferences.readingMode.name);
    await storage.setBool('pdf-double-page', preferences.doublePage);
    await storage.setString('pdf-page-fit', preferences.fit.name);
    await storage.setString('pdf-scroll-direction', preferences.direction.name);
    await storage.setString('pdf-background', preferences.background.name);
    await storage.setDouble('pdf-page-gap', preferences.pageGap);
    await storage.setBool('pdf-page-shadow', preferences.pageShadow);
    await storage.setBool('pdf-invert-colors', preferences.invertColors);
  }
}
