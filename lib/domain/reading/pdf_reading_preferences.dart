enum PdfPageFit { page, width }

enum PdfScrollDirection { vertical, horizontal }

enum PdfReaderBackground { gray, black, sepia, light }

class PdfReadingPreferences {
  const PdfReadingPreferences({
    this.fit = PdfPageFit.page,
    this.doublePage = false,
    this.direction = PdfScrollDirection.vertical,
    this.background = PdfReaderBackground.gray,
    this.pageGap = 8,
    this.pageShadow = true,
    this.invertColors = false,
  });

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
    PdfReaderBackground? background,
    double? pageGap,
    bool? pageShadow,
    bool? invertColors,
  }) => PdfReadingPreferences(
    doublePage: doublePage ?? this.doublePage,
    fit: fit ?? this.fit,
    direction: direction ?? this.direction,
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
