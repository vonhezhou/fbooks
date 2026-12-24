import 'dart:async';
import 'dart:io';

import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:flutter_tts/flutter_tts.dart';

class SystemSpeechEngine implements SpeechEngine {
  final FlutterTts _tts = FlutterTts();
  Future<List<SpeechVoice>>? _initialization;
  Completer<bool>? _utterance;
  int _generation = 0;

  @override
  Future<List<SpeechVoice>> initialize() async {
    try {
      return await (_initialization ??= _initialize());
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<List<SpeechVoice>> _initialize() async {
    if (Platform.isLinux) {
      throw UnsupportedError('System speech is unavailable on Linux');
    }
    _tts.setCompletionHandler(() => _finish(true));
    _tts.setCancelHandler(() => _finish(false));
    _tts.setErrorHandler((message) {
      final pending = _utterance;
      _utterance = null;
      if (pending != null && !pending.isCompleted) {
        pending.completeError(StateError('$message'));
      }
    });
    // 由应用维护每段完成信号，避免插件停止后遗留未完成的方法调用。
    await _tts.awaitSpeakCompletion(false);
    if (Platform.isIOS) {
      await _tts.setSharedInstance(true);
      await _tts.autoStopSharedSession(false);
    }
    final raw = await _tts.getVoices as List;
    final voices = <String, SpeechVoice>{};
    for (final entry in raw) {
      final data = Map<String, dynamic>.from(entry as Map);
      final network = data['network_required'];
      if (network == true ||
          network == 1 ||
          network == '1' ||
          network == 'true') {
        continue;
      }
      final name = data['name'] as String?;
      final locale = data['locale'] as String?;
      if (name == null || locale == null) continue;
      final id = data['identifier'] as String? ?? '$locale/$name';
      voices[id] = SpeechVoice(
        id: id,
        name: name,
        locale: locale,
        gender: SpeechGender.parse(data['gender']),
      );
    }
    final result = voices.values.toList();
    final preferred = Platform.localeName.split(RegExp('[-_]')).first;
    result.sort((a, b) {
      final ap = a.locale.startsWith(preferred) ? 0 : 1;
      final bp = b.locale.startsWith(preferred) ? 0 : 1;
      return ap != bp
          ? ap.compareTo(bp)
          : '${a.locale}/${a.name}'.compareTo('${b.locale}/${b.name}');
    });
    return List.unmodifiable(result);
  }

  void _finish(bool completed) {
    final pending = _utterance;
    _utterance = null;
    if (pending != null && !pending.isCompleted) pending.complete(completed);
  }

  @override
  Future<bool> speak(String text, SpeechVoice voice, double rate) async {
    final token = _generation;
    await initialize();
    if (token != _generation) return false;
    await _tts.setVoice({
      'name': voice.name,
      'locale': voice.locale,
      if (Platform.isMacOS || Platform.isIOS) 'identifier': voice.id,
    });
    if (token != _generation) return false;
    await _tts.setSpeechRate(rate);
    if (token != _generation) return false;
    final done = Completer<bool>();
    _utterance = done;
    // 先安装错误处理，原生可能在 speak 返回之前报告失败。
    final completion = done.future;
    unawaited(
      _start(text).catchError((Object error, StackTrace stack) {
        if (identical(_utterance, done)) {
          _utterance = null;
          if (!done.isCompleted) done.completeError(error, stack);
        }
      }),
    );
    return completion;
  }

  Future<void> _start(String text) async {
    final result = await _tts.speak(text);
    if (result != 1) throw StateError('System speech rejected the passage');
  }

  @override
  Future<void> stop() async {
    ++_generation;
    final pending = _utterance;
    if (pending == null) return;
    await _tts.stop();
    // 原生取消回调到达后才允许下一段接管，防止迟到信号推进新队列。
    await pending.future.timeout(const Duration(seconds: 3));
  }
}
