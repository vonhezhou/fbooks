import 'package:fbooks/data/speech/edge_speech_engine.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:tts_flow_dart/tts_flow_dart.dart';
import 'package:tts_flow_flutter/tts_flow_flutter.dart';

typedef _Session = ({TtsFlow flow, Map<String, TtsVoice> voices});

final class FlowSpeechEngine implements SpeechEngine {
  FlowSpeechEngine({
    required this.createEngine,
    TtsOutput Function()? createOutput,
    this.releaseOnStop = false,
  }) : _createOutput = createOutput ?? StreamAudioOutput.new;

  final Future<TtsEngine> Function() createEngine;
  final TtsOutput Function() _createOutput;
  final bool releaseOnStop;
  Future<_Session>? _opening;
  _Session? _ready;
  int _epoch = 0;
  bool _closed = false;

  Future<_Session> _session() async {
    if (_closed) throw StateError('Speech engine closed');
    if (_ready case final session?) return session;
    final pending = _opening ??= _open(_epoch);
    try {
      return await pending;
    } finally {
      if (identical(_opening, pending)) _opening = null;
    }
  }

  Future<_Session> _open(int epoch) async {
    TtsFlow? flow;
    try {
      final engine = await createEngine();
      flow = TtsFlow(engine: engine, defaultOutput: _createOutput());
      await flow.init();
      final voices = await flow.getAvailableVoices();
      if (voices.isEmpty || _closed || (releaseOnStop && epoch != _epoch)) {
        throw StateError('Speech session unavailable');
      }
      return _ready = (
        flow: flow,
        voices: {for (final voice in voices) voice.voiceId: voice},
      );
    } catch (_) {
      await flow?.dispose();
      throw StateError('Online speech unavailable');
    }
  }

  @override
  Future<List<SpeechVoice>> initialize() async {
    final session = await _session();
    return [
      for (final voice in session.voices.values)
        SpeechVoice(
          id: voice.voiceId,
          name: voice.displayName ?? voice.voiceId,
          locale: voice.locale ?? 'zh',
          gender: voice is EdgeTtsVoice
              ? SpeechGender.parse(voice.gender)
              : null,
        ),
    ];
  }

  @override
  Future<bool> speak(String text, SpeechVoice voice, double rate) async {
    final epoch = _epoch;
    try {
      final session = await _session();
      if (epoch != _epoch) return false;
      final flow = session.flow;
      final selected = session.voices[voice.id];
      if (selected == null) throw StateError('Unknown voice');
      flow.voice = selected;
      final engine = flow.engine;
      if (engine.maxSpeed > 0) {
        flow.speed = (rate * 2).clamp(engine.minSpeed, engine.maxSpeed);
      }
      final request = flow.speak(text);
      // 合成封口后设备可能还有缓存，只有播放完成才能推进正文定位。
      final played = request.events.any(
        (event) => event.type == TtsRequestEventType.requestPlaybackCompleted,
      );
      final result = await request.synthesisResult;
      final completed = await played;
      if (epoch != _epoch || result is TtsSynthesisStoppedResult) return false;
      if (result is TtsSynthesisCompletedResult && completed) return true;
    } catch (_) {
      if (epoch != _epoch) return false;
    }
    // 服务端和设备的原始异常可能含正文或授权信息。
    throw StateError('Online speech failed');
  }

  @override
  Future<void> stop() async {
    ++_epoch;
    final session = _ready;
    // 凭据型引擎在停止时释放，下一次播放或试听都重新读取密钥。
    if (releaseOnStop || _closed) {
      _opening = null;
      _ready = null;
      await session?.flow.dispose();
    } else {
      await session?.flow.stopSession();
    }
  }

  Future<void> close() {
    _closed = true;
    return stop();
  }
}
