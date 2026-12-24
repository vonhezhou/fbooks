import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dart_edge_tts/dart_edge_tts.dart' as edge;
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:tts_flow_dart/tts_flow_dart.dart';

/// 每次只合成当前句。临时文件与播放器均由该次请求独占。
class EdgeSpeechEngine implements SpeechEngine {
  EdgeSpeechEngine(this._createPlayer, {edge.EdgeTts? client})
    : _client = client ?? edge.EdgeTts();

  final AudioEngine Function() _createPlayer;
  final edge.EdgeTts _client;
  final _voices = <String, edge.Voice>{};
  _Passage? _active;
  int _sequence = 0;

  @override
  Future<List<SpeechVoice>> initialize() async {
    if (_voices.isEmpty) {
      final voices = await _client.listVoices().timeout(
        const Duration(seconds: 20),
      );
      for (final voice in voices) {
        _voices[voice.shortName] = voice;
      }
    }
    final language = Platform.localeName.split(RegExp('[-_]')).first;
    final result = [
      for (final v in _voices.values)
        SpeechVoice(
          id: v.shortName,
          name: v.localName.isEmpty ? v.shortName : v.localName,
          locale: v.locale,
          gender: SpeechGender.parse(v.gender),
        ),
    ];
    result.sort((a, b) {
      final preferred = a.locale.startsWith(language);
      if (preferred != b.locale.startsWith(language)) return preferred ? -1 : 1;
      return a.id.compareTo(b.id);
    });
    return result;
  }

  @override
  Future<bool> speak(String text, SpeechVoice voice, double rate) async {
    final selected = _voices[voice.id];
    if (selected == null || _active != null) {
      throw StateError('Invalid Edge request');
    }
    final id = 'passage-${++_sequence}';
    final events = _client
        .stream(
          edge.TtsUtterance(id: id, text: text),
          voice: selected,
          options: edge.TtsOptions(rate: (rate * 2).clamp(.5, 2.0)),
        )
        .timeout(const Duration(seconds: 30));
    final task = _active = _Passage(StreamIterator(events));
    try {
      return await task.run(id, _createPlayer);
    } finally {
      _active = null;
      task.done.complete();
    }
  }

  @override
  Future<void> stop() async {
    final task = _active;
    if (task == null) return;
    task.cancel();
    await task.done.future;
  }

  Future<void> close() async {
    await stop();
    await _client.close();
  }
}

class _Passage {
  _Passage(this.events);
  final StreamIterator<edge.TtsEvent> events;
  final done = Completer<void>();
  final _stop = Completer<bool>();
  void cancel() {
    if (!_stop.isCompleted) _stop.complete(false);
  }

  Future<bool> run(String id, AudioEngine Function() createPlayer) async {
    final audio = BytesBuilder(copy: false);
    var completed = false;
    try {
      while (await Future.any([events.moveNext(), _stop.future])) {
        final event = events.current;
        if (event.utteranceId != id ||
            completed ||
            event is edge.TtsUtteranceCancelled) {
          throw const FormatException('Unexpected Edge event');
        }
        if (event is edge.TtsAudioChunk) {
          if (audio.length + event.bytes.length > 4 * 1024 * 1024) {
            throw const FormatException('Oversized speech passage');
          }
          audio.add(event.bytes);
        }
        if (event is edge.TtsUtteranceCompleted) completed = true;
      }
    } finally {
      await events.cancel();
    }
    if (_stop.isCompleted) return false;
    if (!completed) throw const FormatException('Incomplete speech');
    final bytes = audio.takeBytes();
    final header = Mp3FrameHeader.parse(bytes);
    if (header.layer != Mp3Layer.layer3 ||
        bytes.length < header.frameLengthBytes) {
      throw const FormatException('Invalid speech audio');
    }
    final directory = await Directory.systemTemp.createTemp('fbooks-speech-');
    try {
      final file = await File.fromUri(directory.uri.resolve('sentence.mp3'))
          .writeAsBytes(bytes);
      if (_stop.isCompleted) return false;
      final player = createPlayer();
      try {
        await player.load(file.uri, Duration.zero);
        if (_stop.isCompleted) return false;
        // 只以设备播放完成为准，合成结束时还不能移动书中位置。
        final result = Completer<bool>();
        final subscription = player.changes.listen((state) {
          if (result.isCompleted) return;
          if (state.error != null) {
            result.completeError(state.error!);
          } else if (state.completed) {
            result.complete(true);
          }
        });
        try {
          final finished = Future.any([_stop.future, result.future]);
          await player.play();
          return await finished;
        } finally {
          await subscription.cancel();
        }
      } finally {
        await player.close();
      }
    } finally {
      await directory.delete(recursive: true);
    }
  }
}
