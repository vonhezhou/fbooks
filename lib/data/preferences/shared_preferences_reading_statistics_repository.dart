import 'dart:convert';

import 'package:fbooks/domain/statistics/reading_statistics.dart';
import 'package:shared_preferences/shared_preferences.dart';

const readingStatisticsPreferencesKey = 'reading-statistics.v1';
ReadingStatisticsPreferences decodeReadingStatisticsPreferences(
  String encoded,
) {
  final value = jsonDecode(encoded) as Map<String, dynamic>;
  final minutes = value['idleMinutes'];
  if (value['version'] != 1 || minutes is! int || minutes < 1 || minutes > 60) {
    throw const FormatException('Invalid statistics preferences');
  }
  return ReadingStatisticsPreferences(idleMinutes: minutes);
}

class SharedPreferencesReadingStatisticsRepository
    implements ReadingStatisticsPreferencesRepository {
  @override
  Future<ReadingStatisticsPreferences> load() async {
    final value = (await SharedPreferences.getInstance()).getString(
      readingStatisticsPreferencesKey,
    );
    return value == null
        ? const ReadingStatisticsPreferences()
        : decodeReadingStatisticsPreferences(value);
  }

  @override
  Future<void> save(ReadingStatisticsPreferences value) async {
    final encoded = jsonEncode({
      'version': 1,
      'idleMinutes': value.idleMinutes,
    });
    decodeReadingStatisticsPreferences(encoded);
    final prefs = await SharedPreferences.getInstance();
    try {
      if (!await prefs.setString(readingStatisticsPreferencesKey, encoded)) {
        throw StateError('Could not save statistics preferences');
      }
    } catch (_) {
      await prefs.reload();
      rethrow;
    }
  }
}
