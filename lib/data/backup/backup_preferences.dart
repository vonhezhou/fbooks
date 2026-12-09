import 'package:fbooks/data/audio/shared_preferences_media_overlay_progress.dart';

import 'dart:convert';

import 'package:fbooks/data/preferences/shared_preferences_page_reading_override_repository.dart';
import 'package:fbooks/data/preferences/shared_preferences_reader_assistance_repository.dart';
import 'package:fbooks/data/preferences/shared_preferences_reading_statistics_repository.dart';
import 'package:fbooks/data/preferences/text_reading_preferences_codec.dart';

import 'package:shared_preferences/shared_preferences.dart';

const _exact = {
  SharedPreferencesMediaOverlayProgress.key,
  readingStatisticsPreferencesKey,
  readerAssistanceKey,
  'app.theme-mode',
  'app.locale',
  'app.log-level',
  'app.group-books-by-series',
  'app.book-cover-style',
  'app.audiobook-cover-style',
  'text-reading-preferences.v1',
  'text-font-id',
  'text-fallback-font-id',
  'text-reading-mode',
  'text-double-page',
  'text-reading-font-size',
  'text-reading-line-height',
  'text-reading-horizontal-padding',
  'text-reading-appearance',
  'comic-reading-style',
  'comic-reading-mode',
  'comic-double-page',
  'comic-page-gap',
  'comic-background',
  'comic-archive-file-name-encodings',
  'pdf-reading-style',
  'pdf-double-page',
  'pdf-page-fit',
  'pdf-scroll-direction',
  'pdf-background',
  'pdf-page-gap',
  'pdf-page-shadow',
  'pdf-invert-colors',
  'reader-page-curl-renderer',
  'reader-show-time-in-fullscreen',
  'search.history',
  'search.source-ids',
};

bool isBackupPreference(String key) =>
    _exact.contains(key) || _bookPreferencePrefix(key) != null;

String? _bookPreferencePrefix(String key) => const [
  'text-book-preferences.',
  'comic-book-preferences.',
  'pdf-book-preferences.',
].where(key.startsWith).firstOrNull;

Map<String, Object> readBackupPreferences(SharedPreferences preferences) => {
  for (final key in preferences.getKeys())
    if (isBackupPreference(key) && preferences.get(key) != null)
      key: preferences.get(key)!,
};

String _group(String key) {
  if (_bookPreferencePrefix(key) != null ||
      key == 'comic-archive-file-name-encodings') {
    return key;
  }
  if (key.startsWith('text-')) return 'text';
  if (key.startsWith('comic-')) return 'comic';
  if (key.startsWith('pdf-')) return 'pdf';
  if (key.startsWith('reader-')) return 'reader';
  if (key.startsWith('app.')) return 'app';
  return key;
}

Map<String, Object?> selectBackupPreferences(
  Map<String, Object?> incoming,
  Map<String, Object> local,
  Set<String> existingBooks,
  Map<String, String> sources,
) {
  final protected = local.keys.map(_group).toSet();
  final result = <String, Object?>{};
  for (final entry in incoming.entries) {
    if (!isBackupPreference(entry.key)) {
      throw const FormatException('Unsupported backup preference');
    }
    if (entry.key == 'comic-archive-file-name-encodings') {
      final values = Map<String, dynamic>.from(
        jsonDecode(entry.value as String) as Map,
      );
      values.removeWhere((key, value) => existingBooks.contains(key));
      if (values.isNotEmpty) result[entry.key] = jsonEncode(values);
      continue;
    }
    final bookPrefix = _bookPreferencePrefix(entry.key);
    if (bookPrefix != null &&
        existingBooks.contains(entry.key.substring(bookPrefix.length))) {
      continue;
    }
    if (protected.contains(_group(entry.key))) continue;
    result[entry.key] = entry.key == 'search.source-ids'
        ? [for (final id in entry.value as List) sources[id] ?? id]
        : entry.value;
  }
  return result;
}

Future<void> applyBackupPreference(
  SharedPreferences preferences,
  String key,
  Object? value,
) async {
  if (!isBackupPreference(key)) {
    throw const FormatException('Unsupported backup preference');
  }
  if (key == 'comic-archive-file-name-encodings') {
    final incoming = Map<String, dynamic>.from(
      jsonDecode(value as String) as Map,
    );
    final current = preferences.getString(key);
    final merged = {
      ...incoming,
      if (current != null)
        ...Map<String, dynamic>.from(jsonDecode(current) as Map),
    };
    if (!await preferences.setString(key, jsonEncode(merged))) {
      throw StateError('Could not restore archive preferences');
    }
    return;
  }
  if (preferences.containsKey(key)) return;
  final saved = switch (value) {
    bool value => await preferences.setBool(key, value),
    int value => await preferences.setInt(key, value),
    double value => await preferences.setDouble(key, value),
    String value => await preferences.setString(key, value),
    List value => await preferences.setStringList(key, value.cast<String>()),
    _ => throw const FormatException('Unsupported preference value'),
  };
  if (!saved) throw StateError('Could not restore preferences');
}

Map<String, Object?> validateBackupPreferences(Map<String, Object?> values) {
  const booleans = {
    'app.group-books-by-series',
    'text-double-page',
    'comic-double-page',
    'pdf-double-page',
    'pdf-page-shadow',
    'pdf-invert-colors',
    'reader-show-time-in-fullscreen',
  };
  const numbers = {
    'text-reading-font-size',
    'text-reading-line-height',
    'text-reading-horizontal-padding',
    'comic-page-gap',
    'pdf-page-gap',
  };
  final result = <String, Object?>{};
  for (final entry in values.entries) {
    final key = entry.key;
    final value = entry.value;
    if (!isBackupPreference(key)) {
      throw const FormatException('Unsupported backup setting');
    }
    if (booleans.contains(key)) {
      if (value is! bool) {
        throw const FormatException('Invalid boolean preference');
      }
    } else if (numbers.contains(key)) {
      if (value is! num || !value.isFinite) {
        throw const FormatException('Invalid numeric preference');
      }
      result[key] = value.toDouble();
      continue;
    } else if (key == SharedPreferencesMediaOverlayProgress.key) {
      if (value is! String) {
        throw const FormatException('Invalid narration checkpoint');
      }
      SharedPreferencesMediaOverlayProgress.validate(value);
    } else if (key == 'search.history' || key == 'search.source-ids') {
      if (value is! List || !value.every((item) => item is String)) {
        throw const FormatException('Invalid list preference');
      }
    } else {
      if (value is! String) {
        throw const FormatException('Invalid string preference');
      }
      if (key == 'text-reading-preferences.v1' ||
          key.startsWith('text-book-preferences.')) {
        decodeTextReadingPreferences(value);
      }
      if (key == 'comic-archive-file-name-encodings') {
        final decoded = jsonDecode(value);
        if (decoded is! Map ||
            !decoded.entries.every(
              (entry) => entry.key is String && entry.value is String,
            )) {
          throw const FormatException('Invalid archive encoding preferences');
        }
      }
      if (key == readingStatisticsPreferencesKey) {
        decodeReadingStatisticsPreferences(value);
      }
      if (key.startsWith('comic-book-preferences.')) {
        decodeComicBookPreferences(value);
      }
      if (key.startsWith('pdf-book-preferences.')) {
        decodePdfBookPreferences(value);
      }
      if (key == readerAssistanceKey) decodeReaderAssistance(value);
      if ((key == 'app.book-cover-style' ||
              key == 'app.audiobook-cover-style') &&
          !const ['ink', 'color'].contains(value)) {
        throw const FormatException('Invalid default cover style');
      }
      if (key == 'app.locale' && value.isEmpty) {
        throw const FormatException('Invalid locale');
      }
    }
    result[key] = value;
  }
  return result;
}
