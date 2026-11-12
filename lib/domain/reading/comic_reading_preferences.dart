enum ComicReaderBackground { black, gray, sepia, light }

enum ComicReadingMode { leftToRight, rightToLeft, vertical }

class ComicReadingPreferences {
  const ComicReadingPreferences({
    this.mode = ComicReadingMode.leftToRight,
    this.doublePage = false,
    this.pageGap = 8,
    this.background = ComicReaderBackground.black,
  });

  static const defaults = ComicReadingPreferences();

  final ComicReadingMode mode;
  final bool doublePage;
  final double pageGap;
  final ComicReaderBackground background;

  bool get usesDoublePage => doublePage && mode != ComicReadingMode.vertical;

  ComicReadingPreferences copyWith({
    ComicReadingMode? mode,
    bool? doublePage,
    double? pageGap,
    ComicReaderBackground? background,
  }) {
    return ComicReadingPreferences(
      mode: mode ?? this.mode,
      doublePage: doublePage ?? this.doublePage,
      pageGap: pageGap ?? this.pageGap,
      background: background ?? this.background,
    );
  }
}
