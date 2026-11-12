import 'package:fbooks/domain/reading/reading_mode.dart';

enum PdfPageFit { page, width }

enum PdfScrollDirection { vertical, horizontal }

enum PdfReaderBackground { gray, black, sepia, light }

class PdfReadingPreferences {
  const PdfReadingPreferences({
    this.fit = PdfPageFit.page,
    this.doublePage = false,
    this.direction = PdfScrollDirection.vertical,
    ReadingMode? readingMode,
    this.background = PdfReaderBackground.gray,
    this.pageGap = 8,
    this.pageShadow = true,
    this.invertColors = false,
  }) : readingMode =
           readingMode ??
           (direction == PdfScrollDirection.vertical
               ? ReadingMode.verticalScroll
               : ReadingMode.horizontalScroll);

  final ReadingMode readingMode;
  bool get usesHorizontalLayout => readingMode != ReadingMode.verticalScroll;

  final PdfPageFit fit;
  final PdfScrollDirection direction;
  final PdfReaderBackground background;
  final bool doublePage;
  final double pageGap;
  final bool pageShadow;
  final bool invertColors;

  PdfReadingPreferences copyWith({
    bool? doublePage,
    PdfPageFit? fit,
    PdfScrollDirection? direction,
    ReadingMode? readingMode,
    PdfReaderBackground? background,
    double? pageGap,
    bool? pageShadow,
    bool? invertColors,
  }) => PdfReadingPreferences(
    doublePage: doublePage ?? this.doublePage,
    fit: fit ?? this.fit,
    direction: direction ?? this.direction,
    readingMode: readingMode ?? (direction == null ? this.readingMode : null),
    background: background ?? this.background,
    pageGap: pageGap ?? this.pageGap,
    pageShadow: pageShadow ?? this.pageShadow,
    invertColors: invertColors ?? this.invertColors,
  );
}

abstract interface class PdfReadingPreferencesRepository {
  Future<PdfReadingPreferences> load();
  Future<void> save(PdfReadingPreferences preferences);
}
