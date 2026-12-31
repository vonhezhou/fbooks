import 'dart:convert';

import 'package:fbooks/data/speech/shared_preferences_speech_repository.dart';
import 'package:fbooks/application/speech/speech_passage.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'round trip persists queue, canonical locator and voice settings',
    () async {
      SharedPreferences.setMockInitialValues({});
      final value = SpeechCheckpoint(
        queue: [
          SpeechQueueItem(
            publicationId: 'book',
            title: 'Book',
            locator: speechPassages(
              const FlowChapter(
                index: 3,
                title: '',
                text: 'Hello world!',
                sourceKey: 'body',
              ),
            ).single.locator,
          ),
        ],
        voiceId: 'installed',
        rate: .7,
        recentSystem: ['installed'],
        recentEdge: ['online'],
        recentMimo: ['reader'],
      );
      final repo = SharedPreferencesSpeechRepository();
      await repo.save(value);
      final loaded = await SharedPreferencesSpeechRepository().load();
      expect(loaded.voiceId, 'installed');
      expect(loaded.rate, .7);
      expect(loaded.recentSystem, ['installed']);
      expect(loaded.recentEdge, ['online']);
      expect(loaded.recentMimo, ['reader']);
      expect(loaded.queue.single.locator.textRange!.chapterKey, 'body');
      expect(loaded.queue.single.locator.chapterIndex, 3);
      expect(loaded.queue.single.locator.textRange!.end, 11);
    },
  );
  test('旧版 v1 保留系统音色与 Edge 历史，MiMo 最近音色可缺省且独立限五条', () {
    final legacy = {
      'version': 1,
      'index': 0,
      'voice': 'local',
      'rate': .6,
      'recentSystem': ['local'],
      'recentEdge': ['edge'],
      'queue': [],
    };
    final old = decodeSpeechCheckpoint(jsonEncode(legacy));
    expect(old.voiceId, 'local');
    expect(old.recentEdge, ['edge']);
    expect(old.recentMimo, isEmpty);
    final withMimo = decodeSpeechCheckpoint(
      jsonEncode({
        ...legacy,
        'recentMimo': ['a', 1, 'b', 'a', 'c', 'd', 'e', 'f'],
      }),
    );
    expect(withMimo.recentMimo, ['a', 'b', 'c', 'd', 'e']);
    expect(jsonDecode(encodeSpeechCheckpoint(withMimo)), {
      ...legacy,
      'recentMimo': ['a', 'b', 'c', 'd', 'e'],
    });
  });
  test('invalid version, rate and queue cursor are rejected', () {
    final valid = jsonDecode(
      encodeSpeechCheckpoint(const SpeechCheckpoint()),
    ) as Map<String, dynamic>;
    for (final change in [
      {'version': 2},
      {'rate': 0},
      {'rate': 2},
      {'index': 1},
      {'index': -1},
    ]) {
      expect(
        () => decodeSpeechCheckpoint(jsonEncode({...valid, ...change})),
        throwsFormatException,
      );
    }
  });
}
