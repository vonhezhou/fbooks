import 'dart:convert';

import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:shared_preferences/shared_preferences.dart';

const speechCheckpointKey = 'speech-playback.v1';

String encodeSpeechCheckpoint(SpeechCheckpoint value) => jsonEncode({
  'version': 1,
  'index': value.index,
  'voice': value.voiceId,
  'rate': value.rate,
  'recentSystem': value.recentSystem,
  'recentEdge': value.recentEdge,
  'recentMimo': value.recentMimo,
  'queue': [
    for (final item in value.queue)
      {
        'id': item.publicationId,
        'title': item.title,
        'type': ReadingLocatorCodec.encode(item.locator).type,
        'locator': ReadingLocatorCodec.encode(item.locator).value,
      },
  ],
});

SpeechCheckpoint decodeSpeechCheckpoint(String encoded) {
  final data = jsonDecode(encoded) as Map<String, dynamic>;
  final index = data['index'] as int;
  final rate = (data['rate'] as num).toDouble();
  final queue = <SpeechQueueItem>[];
  for (final item in data['queue'] as List) {
    final locator = ReadingLocatorCodec.decode(
      type: item['type'] as String,
      value: item['locator'] as String,
    );
    if (locator is! TextOffsetLocator ||
        locator.chapterIndex < 0 ||
        locator.offset < 0 ||
        (item['id'] as String).isEmpty) {
      throw const FormatException('Invalid speech queue item');
    }
    queue.add(
      SpeechQueueItem(
        publicationId: item['id'] as String,
        title: item['title'] as String,
        locator: locator,
      ),
    );
  }
  if (data['version'] != 1 ||
      !rate.isFinite ||
      rate < .1 ||
      rate > 1 ||
      index < 0 ||
      (queue.isEmpty ? index != 0 : index >= queue.length) ||
      queue.map((item) => item.publicationId).toSet().length != queue.length) {
    throw const FormatException('Invalid speech checkpoint');
  }
  List<String> recent(Object? data) => data is List
      ? List.unmodifiable(data.whereType<String>().toSet().take(5))
      : const [];
  return SpeechCheckpoint(
    recentSystem: recent(data['recentSystem']),
    recentEdge: recent(data['recentEdge']),
    recentMimo: recent(data['recentMimo']),
    queue: List.unmodifiable(queue),
    index: index,
    voiceId: data['voice'] as String?,
    rate: rate,
  );
}

class SharedPreferencesSpeechRepository implements SpeechPlaybackRepository {
  @override
  Future<SpeechCheckpoint> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(
      speechCheckpointKey,
    );
    return raw == null ? const SpeechCheckpoint() : decodeSpeechCheckpoint(raw);
  }

  @override
  Future<void> save(SpeechCheckpoint value) async {
    final encoded = encodeSpeechCheckpoint(value);
    decodeSpeechCheckpoint(encoded);
    final prefs = await SharedPreferences.getInstance();
    try {
      if (!await prefs.setString(speechCheckpointKey, encoded)) {
        throw StateError('Could not save speech checkpoint');
      }
    } catch (_) {
      await prefs.reload();
      rethrow;
    }
  }
}
