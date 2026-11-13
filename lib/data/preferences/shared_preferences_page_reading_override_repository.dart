import 'dart:convert';

import 'package:fbooks/domain/reading/comic_reading_preferences.dart';
import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';
import 'package:fbooks/domain/reading/reading_mode.dart';
import 'package:fbooks/domain/reading/reading_preference_override_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesPageReadingOverrideRepository<T>
    implements ReadingPreferenceOverrideRepository<T> {
  SharedPreferencesPageReadingOverrideRepository({
    required this.prefix,
    required this.decode,
    required this.encode,
  });
  final String prefix;
  final T Function(String) decode;
  final String Function(T) encode;

  @override
  Future<T?> load(String publicationId) async {
    final value = (await SharedPreferences.getInstance()).getString(
      '$prefix$publicationId',
    );
    return value == null ? null : decode(value);
  }

  @override
  Future<void> save(String publicationId, T preferences) async {
    final value = encode(preferences);
    decode(value);
    final storage = await SharedPreferences.getInstance();
    try {
      if (!await storage.setString('$prefix$publicationId', value)) {
        throw StateError('Could not save book preferences');
      }
    } catch (_) {
      await storage.reload();
      rethrow;
    }
  }
}

Map<String, dynamic> _decode(String encoded) {
  final value = jsonDecode(encoded) as Map<String, dynamic>;
  final gap = value['pageGap'];
  if (value['version'] != 1 ||
      gap is! num ||
      !gap.isFinite ||
      gap < 0 ||
      gap > 32) {
    throw const FormatException('Invalid book reading preferences');
  }
  return value;
}

ComicReadingPreferences decodeComicBookPreferences(String encoded) {
  final value = _decode(encoded);
  return ComicReadingPreferences(
    mode: ComicReadingMode.values.byName(value['mode'] as String),
    readingMode: ReadingMode.values.byName(value['readingMode'] as String),
    doublePage: value['doublePage'] as bool,
    pageGap: (value['pageGap'] as num).toDouble(),
    background: ComicReaderBackground.values.byName(
      value['background'] as String,
    ),
  );
}

String encodeComicBookPreferences(ComicReadingPreferences value) => jsonEncode({
  'version': 1,
  'mode': value.mode.name,
  'readingMode': value.readingMode.name,
  'doublePage': value.doublePage,
  'pageGap': value.pageGap,
  'background': value.background.name,
});

PdfReadingPreferences decodePdfBookPreferences(String encoded) {
  final value = _decode(encoded);
  return PdfReadingPreferences(
    readingMode: ReadingMode.values.byName(value['readingMode'] as String),
    fit: PdfPageFit.values.byName(value['fit'] as String),
    direction: PdfScrollDirection.values.byName(value['direction'] as String),
    doublePage: value['doublePage'] as bool,
    pageGap: (value['pageGap'] as num).toDouble(),
    background: PdfReaderBackground.values.byName(
      value['background'] as String,
    ),
    pageShadow: value['pageShadow'] as bool,
    invertColors: value['invertColors'] as bool,
  );
}

String encodePdfBookPreferences(PdfReadingPreferences value) => jsonEncode({
  'version': 1,
  'readingMode': value.readingMode.name,
  'fit': value.fit.name,
  'direction': value.direction.name,
  'doublePage': value.doublePage,
  'pageGap': value.pageGap,
  'background': value.background.name,
  'pageShadow': value.pageShadow,
  'invertColors': value.invertColors,
});
