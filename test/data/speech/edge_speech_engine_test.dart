import 'dart:async';
import 'dart:typed_data';

import 'package:dart_edge_tts/dart_edge_tts.dart' as edge;
import 'package:fbooks/data/speech/edge_speech_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tts_flow_dart/tts_flow_dart.dart';

const _request = TtsRequest(
  requestKey: 'passage-1',
  utteranceId: 'label',
  text: 'Private passage',
  voice: TtsVoice(voiceId: 'test'),
  options: TtsOptions(speed: 1.5),
);

Uint8List _frame({bool padded = false}) =>
    Uint8List(padded ? 418 : 417)..setAll(0, [255, 251, padded ? 146 : 144, 0]);

class _Client extends edge.EdgeTts {
  final started = Completer<void>();
  late final input = StreamController<edge.TtsEvent>(
    onListen: started.complete,
  );
  late edge.TtsUtterance request;
  late edge.TtsOptions speechOptions;
  late edge.Voice selected;

  @override
  Future<List<edge.Voice>> listVoices({bool refresh = false}) async => [
    edge.Voice(
      name: 'Test',
      shortName: 'test',
      localName: 'Test voice',
      locale: 'en-US',
      gender: 'Female',
      status: 'GA',
    ),
    edge.Voice(
      name: 'Other',
      shortName: 'other',
      locale: 'en-GB',
      gender: 'Male',
      status: 'GA',
    ),
  ];

  @override
  Stream<edge.TtsEvent> stream(
    edge.TtsUtterance utterance, {
    required edge.Voice voice,
    edge.TtsOptions options = const edge.TtsOptions(),
  }) {
    request = utterance;
    selected = voice;
    speechOptions = options;
    return input.stream;
  }

  void audio(Uint8List bytes) =>
      input.add(edge.TtsAudioChunk(request.id, bytes));
  void complete() => input.add(edge.TtsUtteranceCompleted(request.id));
}

void main() {
  late _Client client;
  late EdgeTtsEngine engine;
  late SynthesisControl control;

  Stream<TtsAudioChunk> synthesize() => engine
      .synthesize(_request, control, const TtsAudioSpec.mp3())
      .cast<TtsAudioChunk>();

  setUp(() async {
    client = _Client();
    engine = EdgeTtsEngine(client: client);
    control = SynthesisControl();
    await engine.init();
  });
  tearDown(() async {
    await engine.dispose();
    if (client.started.isCompleted) await client.input.close();
  });

  test('语音保留本地名称和性别，地区精确匹配优先于同语言回退', () async {
    final voice = await engine.getDefaultVoiceForLocale('en_US');
    expect(voice.voiceId, 'test');
    expect(voice.displayName, 'Test voice');
    expect((voice as EdgeTtsVoice).gender, 'Female');
    expect(
      (await engine.getDefaultVoiceForLocale('en-GB')).displayName,
      'other',
    );
    expect(await engine.getAvailableVoices(locale: 'en-AU'), hasLength(2));
  });

  test('同包多帧可提前交付，尾帧待结束确认，编号使用请求键', () async {
    final first = Completer<TtsAudioChunk>();
    final result = synthesize().map((chunk) {
      if (!first.isCompleted) first.complete(chunk);
      return chunk;
    }).toList();
    await client.started.future;
    expect(client.request.id, _request.requestKey);
    expect(client.request.text, _request.text);
    expect(client.selected.shortName, 'test');
    expect(client.speechOptions.rate, 1.5);
    final padded = _frame(padded: true);
    client.audio(Uint8List.fromList([..._frame(), ...padded]));
    expect((await first.future).bytes, _frame());
    client.complete();
    await client.input.close();
    final chunks = await result;
    expect(chunks.map((c) => c.isLastChunk), [false, true]);
    expect(chunks.map((c) => c.sequenceNumber), [0, 1]);
    expect(chunks.map((c) => c.requestKey), everyElement(_request.requestKey));
    expect(chunks.last.bytes, padded);
  });

  test('逐字节拆分帧头与帧体时不丢音频，不输出空分块', () async {
    final result = synthesize().toList();
    await client.started.future;
    client.audio(Uint8List(0));
    for (final byte in [..._frame(), ..._frame()]) {
      client.audio(Uint8List.fromList([byte]));
    }
    client.complete();
    await client.input.close();
    final chunks = await result;
    expect(chunks.map((c) => c.bytes), [_frame(), _frame()]);
    expect(chunks.map((c) => c.isLastChunk), [false, true]);
  });

  test('静默合成时取消会中断等待并等到 SDK 订阅释放', () async {
    final canceling = Completer<void>();
    final release = Completer<void>();
    client.input.onCancel = () {
      canceling.complete();
      return release.future;
    };
    var done = false;
    final result = synthesize().toList().whenComplete(() => done = true);
    await client.started.future;
    control.cancel(CancelReason.stopCurrent);
    await canceling.future;
    await Future<void>.delayed(Duration.zero);
    expect(done, isFalse);
    release.complete();
    expect(await result, isEmpty);
    expect(client.input.hasListener, isFalse);
  });

  test('已交付部分音频后断流，不伪造末块或传出原文与密钥', () async {
    final chunks = <TtsAudioChunk>[];
    final result = expectLater(
      synthesize().forEach(chunks.add),
      throwsA(
        isA<TtsError>()
            .having((e) => e.cause, 'cause', isNull)
            .having((e) => e.toString(), 'text', isNot(contains(_request.text)))
            .having((e) => e.toString(), 'key', isNot(contains('secret'))),
      ),
    );
    await client.started.future;
    client.audio(Uint8List.fromList([..._frame(), ..._frame()]));
    client.input.addError(StateError('${_request.text} token=secret'));
    await result;
    expect(chunks.single.isLastChunk, isFalse);
    expect(client.input.hasListener, isFalse);
  });

  test('已取消或语音不可用时不发送正文', () async {
    const unknown = TtsRequest(
      requestKey: 'unknown',
      text: 'Private passage',
      voice: TtsVoice(voiceId: 'missing'),
    );
    await expectLater(
      engine.synthesize(unknown, control, const TtsAudioSpec.mp3()).toList(),
      throwsA(
        isA<TtsError>().having(
          (e) => e.code,
          'code',
          TtsErrorCode.invalidRequest,
        ),
      ),
    );
    control.cancel(CancelReason.stopCurrent);
    expect(await synthesize().toList(), isEmpty);
    expect(client.started.isCompleted, isFalse);
  });

  group('拒绝残缺或错误的合成结果', () {
    void rejects(String name, void Function() send) {
      test(name, () async {
        final result = expectLater(
          synthesize().toList(),
          throwsA(isA<TtsError>()),
        );
        await client.started.future;
        send();
        await client.input.close();
        await result;
        expect(client.input.hasListener, isFalse);
      });
    }

    rejects('缺失结束', () => client.audio(_frame()));
    rejects('空结果', () => client.complete());
    rejects('旧编号', () {
      client.audio(_frame());
      client.input.add(edge.TtsUtteranceCompleted(_request.utteranceId));
    });
    rejects('结束后仍有事件', () {
      client.audio(_frame());
      client.complete();
      client.complete();
    });
    rejects('服务端取消', () {
      client.audio(_frame());
      client.input.add(edge.TtsUtteranceCancelled(client.request.id));
      client.complete();
    });
    rejects('帧头错误', () {
      client.audio(Uint8List(500));
      client.complete();
    });
    rejects('帧头残缺', () {
      client.audio(_frame().sublist(0, 3));
      client.complete();
    });
    rejects('帧体残缺', () {
      client.audio(_frame().sublist(0, 416));
      client.complete();
    });
    rejects('累计超过 4 MiB', () {
      final frame = _frame();
      final block = Uint8List(frame.length * 1024);
      for (var offset = 0; offset < block.length; offset += frame.length) {
        block.setAll(offset, frame);
      }
      for (var i = 0; i < 10; i++) {
        client.audio(block);
      }
      client.complete();
    });
  });
}
