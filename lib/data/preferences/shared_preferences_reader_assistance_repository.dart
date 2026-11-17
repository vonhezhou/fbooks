import 'dart:convert';

import 'package:fbooks/domain/reading/reader_assistance_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

const readerAssistanceKey = 'reader-assistance.v1';

String encodeReaderAssistance(ReaderAssistancePreferences value) => jsonEncode({
  'version': 1,
  'speed': value.speed,
  'ruler': value.ruler,
  'focus': value.focus,
  'volumeKeys': value.volumeKeys,
  'position': value.position,
  'bandHeight': value.bandHeight,
  'shortcuts': {
    for (final entry in value.shortcuts.entries)
      entry.key.name: [
        for (final key in entry.value)
          {
            'key': key.keyId,
            'control': key.control,
            'alt': key.alt,
            'shift': key.shift,
            'meta': key.meta,
          },
      ],
  },
});

ReaderAssistancePreferences decodeReaderAssistance(String encoded) {
  final value = jsonDecode(encoded) as Map<String, dynamic>;
  if (value['version'] != 1) {
    throw const FormatException('Unsupported assistance preferences version');
  }
  double number(String key, double minimum, double maximum) {
    final n = value[key];
    if (n is! num || !n.isFinite || n < minimum || n > maximum) {
      throw const FormatException('Invalid assistance preference');
    }
    return n.toDouble();
  }

  final shortcuts = <ReaderCommand, List<ReaderShortcut>>{};
  for (final entry in (value['shortcuts'] as Map).entries) {
    shortcuts[ReaderCommand.values.byName(entry.key as String)] = [
      for (final raw in entry.value as List)
        ReaderShortcut(
          raw['key'] as int,
          control: raw['control'] as bool,
          alt: raw['alt'] as bool,
          shift: raw['shift'] as bool,
          meta: raw['meta'] as bool,
        ),
    ];
  }
  final seen = <ReaderShortcut>{};
  for (final shortcut in shortcuts.values.expand((keys) => keys)) {
    if (shortcut.keyId <= 0 || !seen.add(shortcut)) {
      throw const FormatException('Invalid or conflicting shortcut');
    }
  }
  return ReaderAssistancePreferences(
    speed: number('speed', 5, 200),
    position: number('position', 0, 1),
    bandHeight: number('bandHeight', 40, 300),
    ruler: value['ruler'] as bool,
    focus: value['focus'] as bool,
    volumeKeys: value['volumeKeys'] as bool? ?? false,
    shortcuts: Map.unmodifiable(shortcuts),
  );
}

class SharedPreferencesReaderAssistanceRepository
    implements ReaderAssistancePreferencesRepository {
  @override
  Future<ReaderAssistancePreferences> load() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(readerAssistanceKey);
    return value == null
        ? const ReaderAssistancePreferences()
        : decodeReaderAssistance(value);
  }

  @override
  Future<void> save(ReaderAssistancePreferences preferences) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = encodeReaderAssistance(preferences);
    decodeReaderAssistance(encoded);
    try {
      if (!await prefs.setString(readerAssistanceKey, encoded)) {
        throw StateError('Could not save assistance preferences');
      }
    } catch (_) {
      await prefs.reload();
      rethrow;
    }
  }
}
