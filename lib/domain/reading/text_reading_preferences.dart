import 'package:fbooks/domain/reading/reading_mode.dart';

enum TextReadingAppearance { light, dark, sepia, gray }

enum TextReadingMode { paged, scroll, horizontal }

class TextReadingPreferences {
  const TextReadingPreferences({
    this.fontSize = 18,
    this.fontId = '',
    this.fallbackFontId = '',
    this.mode = TextReadingMode.paged,
    this.doublePage = false,
    this.lineHeight = 1.7,
    this.horizontalPadding = 24,
    this.appearance = TextReadingAppearance.light,
  });

  static const defaults = TextReadingPreferences();

  final TextReadingMode mode;
  final bool doublePage;
  final double fontSize;
  final String fontId;
  final String fallbackFontId;
  final double lineHeight;
  final double horizontalPadding;
  final TextReadingAppearance appearance;

  ReadingMode get readingMode => switch (mode) {
    TextReadingMode.paged => ReadingMode.paperCurl,
    TextReadingMode.scroll => ReadingMode.verticalScroll,
    TextReadingMode.horizontal => ReadingMode.horizontalScroll,
  };

  bool get usesDoublePage => doublePage && mode != TextReadingMode.scroll;

  TextReadingPreferences copyWith({
    TextReadingMode? mode,
    ReadingMode? readingMode,
    bool? doublePage,
    double? fontSize,
    String? fontId,
    String? fallbackFontId,
    double? lineHeight,
    double? horizontalPadding,
    TextReadingAppearance? appearance,
  }) {
    return TextReadingPreferences(
      mode: readingMode == null
          ? mode ?? this.mode
          : switch (readingMode) {
              ReadingMode.paperCurl => TextReadingMode.paged,
              ReadingMode.verticalScroll => TextReadingMode.scroll,
              ReadingMode.horizontalScroll => TextReadingMode.horizontal,
            },
      doublePage: doublePage ?? this.doublePage,
      fontSize: fontSize ?? this.fontSize,
      fontId: fontId ?? this.fontId,
      fallbackFontId: fallbackFontId ?? this.fallbackFontId,
      lineHeight: lineHeight ?? this.lineHeight,
      horizontalPadding: horizontalPadding ?? this.horizontalPadding,
      appearance: appearance ?? this.appearance,
    );
  }
}
