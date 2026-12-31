import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dart_edge_tts/dart_edge_tts.dart' as edge;
import 'package:fbooks/data/speech/edge_speech_engine.dart';
import 'package:fbooks/data/speech/flow_speech_engine.dart';
import 'package:fbooks/data/speech/secure_mimo_api_key_store.dart';
import 'package:fbooks/data/storage/secure_credential_storage.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tts_flow_dart/tts_flow_dart.dart';

const _text = 'Private sentence';
const _key = 'private-test-key';

class _Client extends edge.EdgeTts {
  late edge.Voice selected;
  late double rate;
  Stream<edge.TtsEvent>? pending;

  @override
  Future<List<edge.Voice>> listVoices({bool refresh = false}) async => [
    for (final id in ['a', 'b'])
      edge.Voice(
        name: id,
        shortName: id,
        localName: 'Voice $id',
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
  }) async* {
    selected = voice;
    rate = options.rate;
    if (pending case final stream?) {
      yield* stream;
      return;
    }
    yield edge.TtsAudioChunk(
      utterance.id,
      Uint8List(417)..setAll(0, [255, 251, 144, 0]),
    );
    yield edge.TtsUtteranceCompleted(utterance.id);
  }
}

/// 只替代设备，保留 TtsFlow 的合成、队列和回执路由。
final class _Speaker implements TtsOutput, PlaybackControllableOutput {
  _Speaker(this.onWritten);
  final void Function(_Speaker) onWritten;
  final _completed =
      StreamController<TtsOutputPlaybackCompletedEvent>.broadcast();
  final _failed = StreamController<TtsOutputPlaybackFailedEvent>.broadcast();
  late TtsOutputWriteContext context;
  bool active = false;
  bool stopped = false;
  bool disposed = false;
  int bytes = 0;

  @override
  String get outputId => 'speaker';
  @override
  Set<AudioCapability> get inAudioCapabilities => {
    const Mp3Capability(),
    PcmCapability.wav(),
  };
  @override
  Stream<TtsOutputPlaybackCompletedEvent> get playbackCompletedEvents =>
      _completed.stream;
  @override
  Stream<TtsOutputPlaybackFailedEvent> get playbackFailedEvents =>
      _failed.stream;

  @override
  Future<void> init() async {}

  @override
  Future<void> startWrite(TtsOutputWriteContext writeContext) async {
    context = writeContext;
    bytes = 0;
    active = true;
  }

  @override
  Future<void> writeChunk(TtsChunk chunk) async {
    if (chunk is TtsAudioChunk) bytes += chunk.bytes.length;
  }

  @override
  Future<AudioArtifact> finishWrite() async {
    onWritten(this);
    return PlaybackAudioArtifact(
      requestKey: context.requestKey,
      audioSpec: context.audioSpec,
      playbackId: context.requestKey,
    );
  }

  @override
  Future<void> cancelWrite(SynthesisControl control) async {
    active = false;
  }

  @override
  bool hasActivePlayback(String requestKey) =>
      active && context.requestKey == requestKey;
  @override
  Future<void> pausePlayback(String requestKey) async {}
  @override
  Future<void> resumePlayback(String requestKey) async {}
  @override
  Future<void> stopPlayback(String requestKey) async {
    if (!hasActivePlayback(requestKey)) throw StateError('Wrong playback');
    stopped = true;
    active = false;
  }

  void complete() {
    active = false;
    _completed.add(
      TtsOutputPlaybackCompletedEvent(
        requestKey: context.requestKey,
        outputId: outputId,
        playbackId: context.requestKey,
      ),
    );
  }

  void fail() {
    active = false;
    _failed.add(
      TtsOutputPlaybackFailedEvent(
        requestKey: context.requestKey,
        outputId: outputId,
        playbackId: context.requestKey,
        error: const TtsError(
          code: TtsErrorCode.outputPlaybackFailed,
          message: '$_text $_key',
        ),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _failed.close();
    await _completed.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sanitized = throwsA(
    isA<StateError>()
        .having((e) => e.message, '正文', isNot(contains(_text)))
        .having((e) => e.message, '密钥', isNot(contains(_key))),
  );
  late StreamController<_Speaker> written;
  late FlowSpeechEngine engine;
  late SpeechVoice voice;

  setUp(() {
    written = StreamController<_Speaker>.broadcast();
  });

  tearDown(() async {
    await engine.close();
    await written.close();
  });

  // 让本轮合成终态和播放器事件都能到达订阅者。
  Future<_Speaker> afterWrite() async {
    final speaker = await written.stream.first;
    await Future<void>.delayed(Duration.zero);
    return speaker;
  }

  group('Edge 流式播放', () {
    late _Client client;
    setUp(() async {
      engine = FlowSpeechEngine(
        createEngine: () async => EdgeTtsEngine(client: client = _Client()),
        createOutput: () => _Speaker(written.add),
      );
      voice = (await engine.initialize()).singleWhere((v) => v.id == 'b');
    });

    test('按音色和语速合成，写入完成后等待设备回执', () async {
      expect(voice.name, 'Voice b');
      expect(voice.gender, SpeechGender.female);
      expect(voice.locale, 'en-US');
      var done = false;
      final result = engine
          .speak(_text, voice, .75)
          .whenComplete(() => done = true);
      final speaker = await afterWrite();
      expect(client.selected.shortName, 'b');
      expect(client.rate, 1.5);
      expect(speaker.bytes, 417);
      expect(done, isFalse);
      speaker.complete();
      expect(await result, isTrue);
    });

    test('合成结束后停止会中断设备播放，当前段不算完成', () async {
      final result = engine.speak(_text, voice, .5);
      final speaker = await afterWrite();
      await engine.stop();
      expect(await result, isFalse);
      expect(speaker.stopped, isTrue);
    });

    test('首包前停止会取消静默的网络订阅，同一语音仍可重播', () async {
      final subscribed = Completer<void>();
      final pending = StreamController<edge.TtsEvent>(
        onListen: subscribed.complete,
      );
      client.pending = pending.stream;
      final result = engine.speak(_text, voice, .5);
      await subscribed.future;
      await engine.stop();
      expect(await result, isFalse);
      expect(pending.hasListener, isFalse);
      await pending.close();
      client.pending = null;
      final retry = engine.speak(_text, voice, .5);
      (await afterWrite()).complete();
      expect(await retry, isTrue);
    });

    test('播放失败只传出脱敏错误，同段重试能正常完成', () async {
      final failure = expectLater(engine.speak(_text, voice, .5), sanitized);
      (await afterWrite()).fail();
      await failure;
      final retry = engine.speak(_text, voice, .5);
      (await afterWrite()).complete();
      expect(await retry, isTrue);
    });
  });

  test('MiMo 仅提交当前段，鉴权失败和缺少结束标记都可重试，停止后释放会话', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final store = SecureMimoApiKeyStore(
      storage: SecureCredentialStorage(storage: const FlutterSecureStorage()),
    );
    await store.save(_key);
    final calls = <http.Request>[];
    const chunk =
        'data: {"choices":[{"delta":{"audio":{"data":"AQIDBA=="}}}]}\n\n';
    final httpClient = MockClient((request) async {
      calls.add(request);
      if (calls.length == 1) return http.Response('$_text $_key', 403);
      if (calls.length == 2) return http.Response(chunk, 200);
      return http.Response('${chunk}data: [DONE]\n\n', 200);
    });
    engine = FlowSpeechEngine(
      createEngine: () =>
          http.runWithClient(store.createEngine, () => httpClient),
      createOutput: () => _Speaker(written.add),
      releaseOnStop: true,
    );
    voice = (await engine.initialize()).firstWhere((v) => v.id == 'Mia');
    expect(calls, isEmpty);
    await expectLater(engine.speak(_text, voice, .5), sanitized);
    await expectLater(engine.speak(_text, voice, .5), sanitized);
    final retry = engine.speak(_text, voice, .5);
    final speaker = await afterWrite();
    expect(speaker.bytes, 4);
    expect(speaker.context.voice?.voiceId, 'Mia');
    await engine.stop();
    expect(await retry, isFalse);
    expect(speaker.disposed, isTrue);
    expect(calls, hasLength(3));
    for (final request in calls) {
      expect(request.headers['authorization'], 'Bearer $_key');
      expect(jsonDecode(request.body), {
        'model': 'mimo-v2.5-tts',
        'messages': [
          {'role': 'assistant', 'content': _text},
        ],
        'audio': {'format': 'pcm16', 'voice': 'Mia'},
        'stream': true,
      });
    }
  });
}
