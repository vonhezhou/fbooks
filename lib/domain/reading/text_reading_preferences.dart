import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_mode.dart';

enum TextReadingAppearance { light, dark, sepia, gray }

enum TextReadingAlignment { inherit, start, justify, center }

enum EpubEngine { standard, automatic, original }

enum EpubPageLayout { reflow, automatic, fixed }

enum EpubWritingMode { author, horizontal, vertical }

enum TextReadingMode { paged, scroll, horizontal }

class TextReadingPreferences {
  const TextReadingPreferences({
    this.fontSize = 18,
    this.fontId = '',
    this.fallbackFontId = '',
    this.mode = TextReadingMode.paged,
    this.doublePage = false,
    this.epubEngine = EpubEngine.standard,
    this.epubPageLayout = EpubPageLayout.reflow,
    this.epubWritingMode = EpubWritingMode.author,
    this.plainTextVertical = false,
    this.direction = FlowReadingDirection.automatic,
    this.lineHeight = 1.7,
    this.horizontalPadding = 24,
    this.topPadding = 16,
    this.bottomPadding = 8,
    this.paragraphSpacing = 0,
    this.firstLineIndent = 0,
    this.letterSpacing = 0,
    this.alignment = TextReadingAlignment.inherit,
    this.appearance = TextReadingAppearance.light,
  });

  static const defaults = TextReadingPreferences();

  final TextReadingMode mode;
  final bool doublePage;
  final EpubEngine epubEngine;
  final EpubPageLayout epubPageLayout;
  final EpubWritingMode epubWritingMode;
  final bool plainTextVertical;
  final FlowReadingDirection direction;
  final double fontSize;
  final String fontId;
  final String fallbackFontId;
  final double lineHeight;
  final double horizontalPadding;
  final double topPadding;
  final double bottomPadding;
  final double paragraphSpacing;
  final int firstLineIndent;
  final double letterSpacing;
  final TextReadingAlignment alignment;
  final TextReadingAppearance appearance;

  bool get rightToLeft => direction == FlowReadingDirection.rightToLeft;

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
    EpubEngine? epubEngine,
    EpubPageLayout? epubPageLayout,
    EpubWritingMode? epubWritingMode,
    bool? plainTextVertical,
    FlowReadingDirection? direction,
    double? fontSize,
    String? fontId,
    String? fallbackFontId,
    double? lineHeight,
    double? horizontalPadding,
    double? topPadding,
    double? bottomPadding,
    double? paragraphSpacing,
    int? firstLineIndent,
    double? letterSpacing,
    TextReadingAlignment? alignment,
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
      epubEngine: epubEngine ?? this.epubEngine,
      epubPageLayout: epubPageLayout ?? this.epubPageLayout,
      epubWritingMode: epubWritingMode ?? this.epubWritingMode,
      plainTextVertical: plainTextVertical ?? this.plainTextVertical,
      direction: direction ?? this.direction,
      fontSize: fontSize ?? this.fontSize,
      fontId: fontId ?? this.fontId,
      fallbackFontId: fallbackFontId ?? this.fallbackFontId,
      lineHeight: lineHeight ?? this.lineHeight,
      horizontalPadding: horizontalPadding ?? this.horizontalPadding,
      topPadding: topPadding ?? this.topPadding,
      bottomPadding: bottomPadding ?? this.bottomPadding,
      paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
      firstLineIndent: firstLineIndent ?? this.firstLineIndent,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      alignment: alignment ?? this.alignment,
      appearance: appearance ?? this.appearance,
    );
  }
}
