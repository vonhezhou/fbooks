import 'package:fbooks/domain/reading/flow_reading_direction.dart';

import 'dart:convert';

import 'package:fbooks/domain/reading/text_reading_preferences.dart';

String encodeTextReadingPreferences(TextReadingPreferences value) =>
    jsonEncode({
      'version': 1,
      'mode': value.mode.name,
      'doublePage': value.doublePage,
      'epubEngine': value.epubEngine.name,
      'epubPageLayout': value.epubPageLayout.name,
      'plainTextVertical': value.plainTextVertical,
      'epubWritingMode': value.epubWritingMode.name,
      'direction': value.direction.name,
      'fontSize': value.fontSize,
      'fontId': value.fontId,
      'fallbackFontId': value.fallbackFontId,
      'lineHeight': value.lineHeight,
      'horizontalPadding': value.horizontalPadding,
      'topPadding': value.topPadding,
      'bottomPadding': value.bottomPadding,
      'paragraphSpacing': value.paragraphSpacing,
      'firstLineIndent': value.firstLineIndent,
      'letterSpacing': value.letterSpacing,
      'alignment': value.alignment.name,
      'appearance': value.appearance.name,
    });

TextReadingPreferences decodeTextReadingPreferences(String encoded) {
  final value = jsonDecode(encoded) as Map<String, dynamic>;
  if (value['version'] != 1) {
    throw const FormatException('Unsupported reading preferences version');
  }
  double number(String key, double fallback, double min, double max) {
    final stored = value[key];
    return stored is num && stored.isFinite
        ? stored.toDouble().clamp(min, max)
        : fallback;
  }

  return TextReadingPreferences(
    mode:
        TextReadingMode.values
            .where((mode) => mode.name == value['mode'])
            .firstOrNull ??
        TextReadingMode.paged,
    doublePage: value['doublePage'] == true,
    epubEngine:
        EpubEngine.values
            .where((mode) => mode.name == value['epubEngine'])
            .firstOrNull ??
        EpubEngine.standard,
    epubPageLayout:
        EpubPageLayout.values
            .where((mode) => mode.name == value['epubPageLayout'])
            .firstOrNull ??
        EpubPageLayout.reflow,
    plainTextVertical: value['plainTextVertical'] == true,
    epubWritingMode:
        EpubWritingMode.values
            .where((mode) => mode.name == value['epubWritingMode'])
            .firstOrNull ??
        EpubWritingMode.author,
    direction:
        FlowReadingDirection.values
            .where((direction) => direction.name == value['direction'])
            .firstOrNull ??
        FlowReadingDirection.automatic,
    fontSize: number('fontSize', 18, 14, 28),
    fontId: value['fontId'] is String ? value['fontId'] as String : '',
    fallbackFontId: value['fallbackFontId'] is String
        ? value['fallbackFontId'] as String
        : '',
    lineHeight: number('lineHeight', 1.7, 1.3, 2.1),
    horizontalPadding: number('horizontalPadding', 24, 16, 64),
    topPadding: number('topPadding', 16, 0, 96),
    bottomPadding: number('bottomPadding', 8, 0, 96),
    paragraphSpacing: number('paragraphSpacing', 0, 0, 48),
    firstLineIndent: number('firstLineIndent', 0, 0, 4).round(),
    letterSpacing: number('letterSpacing', 0, 0, 4),
    alignment:
        TextReadingAlignment.values
            .where((alignment) => alignment.name == value['alignment'])
            .firstOrNull ??
        TextReadingAlignment.inherit,
    appearance:
        TextReadingAppearance.values
            .where((appearance) => appearance.name == value['appearance'])
            .firstOrNull ??
        TextReadingAppearance.light,
  );
}
