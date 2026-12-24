import 'dart:async';
import 'dart:typed_data';

import 'package:dart_edge_tts/dart_edge_tts.dart' as edge;
import 'package:fbooks/data/speech/edge_speech_engine.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/audio_fakes.dart';

class _Client extends edge.EdgeTts {
  final input = StreamController<edge.TtsEvent>();
  late String id;
  @override
  Future<List<edge.Voice>> listVoices({bool refresh = false}) async => [
    edge.Voice(
      name: 'Test',
      shortName: 'test',
      locale: 'en-US',
      gender: 'Female',
      status: 'GA',
    ),
  ];
  @override
  Stream<edge.TtsEvent> stream(
    edge.TtsUtterance utterance, {
    required edge.Voice voice,
    edge.TtsOptions options = const edge.TtsOptions(),
  }) {
    id = utterance.id;
    return input.stream;
  }

  void audio() => input.add(
    edge.TtsAudioChunk(id, Uint8List(417)..setAll(0, [255, 251, 144, 0])),
  );
}

void main() {
  late _Client client;
  late TestAudioEngine player;
  late EdgeSpeechEngine engine;
  late SpeechVoice voice;
  setUp(() async {
    client = _Client();
    player = TestAudioEngine();
    engine = EdgeSpeechEngine(() => player, client: client);
    voice = (await engine.initialize()).single;
    expect(voice.gender, SpeechGender.female);
  });
  tearDown(() async {
    await engine.close();
    await client.input.close();
  });
  test('静默合成暂停时等待订阅取消', () async {
    final result = engine.speak('Test', voice, .5);
    expect(client.input.hasListener, isTrue);
    await engine.stop();
    expect(await result, isFalse);
    expect(client.input.hasListener, isFalse);
    expect(player.loadPositions, isEmpty);
  });
  test('分块后断流保留失败，禁止播放残缺片段', () async {
    final failure = StateError('disconnected');
    final result = expectLater(
      engine.speak('Test', voice, .5),
      throwsA(same(failure)),
    );
    client.audio();
    client.input.addError(failure);
    await result;
    expect(player.loadPositions, isEmpty);
    expect(client.input.hasListener, isFalse);
  });

  for (final mode in ['partial', 'empty', 'wrong', 'invalid']) {
    test('拒绝缺失或错误的合成结果 $mode', () async {
      final result = expectLater(
        engine.speak('Test', voice, .5),
        throwsFormatException,
      );
      if (mode == 'partial' || mode == 'wrong') client.audio();
      if (mode == 'invalid') {
        client.input.add(edge.TtsAudioChunk(client.id, Uint8List(500)));
      }
      if (mode != 'partial') {
        client.input.add(
          edge.TtsUtteranceCompleted(mode == 'wrong' ? 'old' : client.id),
        );
      }
      await client.input.close();
      await result;
      expect(player.loadPositions, isEmpty);
    });
  }
  for (final cancel in [false, true]) {
    test('合成结束后等待设备回执，取消=$cancel', () async {
      final started = player.changes.firstWhere((s) => s.playing);
      final result = engine.speak('Test', voice, .5);
      client.audio();
      client.input.add(edge.TtsUtteranceCompleted(client.id));
      await client.input.close();
      await started;
      await Future<void>.microtask(() {});
      if (cancel) {
        await engine.stop();
      } else {
        player.at(const Duration(seconds: 1), playing: false, completed: true);
      }
      expect(await result, !cancel);
      expect(player.events.isClosed, isTrue);
    });
  }
}
