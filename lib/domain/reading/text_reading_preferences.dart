enum TextReadingAppearance { light, dark, sepia, gray }

enum TextReadingMode { paged, scroll }

class TextReadingPreferences {
  const TextReadingPreferences({
    this.fontSize = 18,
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
  final double lineHeight;
  final double horizontalPadding;
  final TextReadingAppearance appearance;

  bool get usesDoublePage => doublePage && mode == TextReadingMode.paged;

  TextReadingPreferences copyWith({
    TextReadingMode? mode,
    bool? doublePage,
    double? fontSize,
    double? lineHeight,
    double? horizontalPadding,
    TextReadingAppearance? appearance,
  }) {
    return TextReadingPreferences(
      mode: mode ?? this.mode,
      doublePage: doublePage ?? this.doublePage,
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      horizontalPadding: horizontalPadding ?? this.horizontalPadding,
      appearance: appearance ?? this.appearance,
    );
  }
}
