import 'package:fbooks/domain/reading/reading_mode.dart';

enum ComicReaderBackground { black, gray, sepia, light }

enum ComicReadingMode { leftToRight, rightToLeft, vertical }

class ComicReadingPreferences {
  const ComicReadingPreferences({
    this.mode = ComicReadingMode.leftToRight,
    ReadingMode? readingMode,
    this.doublePage = false,
    this.pageGap = 8,
    this.background = ComicReaderBackground.black,
  }) : readingMode =
           readingMode ??
           (mode == ComicReadingMode.vertical
               ? ReadingMode.verticalScroll
               : ReadingMode.paperCurl);

  static const defaults = ComicReadingPreferences();

  final ComicReadingMode mode;
  final ReadingMode readingMode;
  final bool doublePage;
  final double pageGap;
  final ComicReaderBackground background;

  bool get usesDoublePage =>
      doublePage && readingMode != ReadingMode.verticalScroll;

  ComicReadingPreferences copyWith({
    ComicReadingMode? mode,
    ReadingMode? readingMode,
    bool? doublePage,
    double? pageGap,
    ComicReaderBackground? background,
  }) {
    return ComicReadingPreferences(
      mode: mode ?? this.mode,
      readingMode: readingMode ?? (mode == null ? this.readingMode : null),
      doublePage: doublePage ?? this.doublePage,
      pageGap: pageGap ?? this.pageGap,
      background: background ?? this.background,
    );
  }
}
