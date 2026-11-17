import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';

class SystemSpeechMedia implements SpeechMedia {
  _SpeechAudioHandler? _handler;
  AudioSession? _session;
  Future<void>? _initialization;
  StreamSubscription<AudioInterruptionEvent>? _interruptions;
  StreamSubscription<void>? _noisy;
  Future<void> _activation = Future.value();

  @override
  Future<void> initialize({
    required Future<void> Function() play,
    required Future<void> Function() pause,
    required Future<void> Function() stop,
    required Future<void> Function() next,
    required Future<void> Function() previous,
    required Future<void> Function(int) select,
  }) => _initialization ??= (() async {
    final handler = _SpeechAudioHandler(
      play,
      pause,
      stop,
      next,
      previous,
      select,
    );
    if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
      _handler = await AudioService.init(
        builder: () => handler,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.github.vonhezhou.fbooks.speech',
          androidNotificationChannelName: 'Read aloud',
          androidNotificationIcon: 'drawable/ic_speech_notification',
          androidStopForegroundOnPause: false,
        ),
      );
    }
    if (Platform.isAndroid || Platform.isIOS) {
      final session = _session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());
      // 来电、其他音频及耳机拔出后保持暂停，等待用户主动继续。
      _interruptions = session.interruptionEventStream.listen((event) {
        if (event.begin) unawaited(pause());
      });
      _noisy = session.becomingNoisyEventStream.listen(
        (_) => unawaited(pause()),
      );
    }
  })();

  @override
  Future<void> setActive(bool active) {
    _activation = _activation.catchError((Object _) {}).then((_) async {
      final session = _session;
      if (session != null && !await session.setActive(active) && active) {
        throw StateError('Audio focus was denied');
      }
    });
    return _activation;
  }

  @override
  void update(SpeechPlayback value) => _handler?.update(value);

  @override
  Future<void> close() async {
    await _interruptions?.cancel();
    await _noisy?.cancel();
    await setActive(false);
    _handler?.playbackState.add(
      PlaybackState(processingState: AudioProcessingState.idle),
    );
  }
}

class _SpeechAudioHandler extends BaseAudioHandler {
  _SpeechAudioHandler(
    this._play,
    this._pause,
    this._stop,
    this._next,
    this._previous,
    this._select,
  );
  final Future<void> Function() _play;
  final Future<void> Function() _pause;
  final Future<void> Function() _stop;
  final Future<void> Function() _next;
  final Future<void> Function() _previous;
  final Future<void> Function(int) _select;
  @override
  Future<void> play() => _play();
  @override
  Future<void> pause() => _pause();
  @override
  Future<void> stop() => _stop();
  @override
  Future<void> skipToNext() => _next();
  @override
  Future<void> skipToPrevious() => _previous();
  @override
  Future<void> skipToQueueItem(int index) => _select(index);
  @override
  Future<void> onTaskRemoved() => pause();
  @override
  Future<void> onNotificationDeleted() => stop();

  void update(SpeechPlayback value) {
    final items = [
      for (final item in value.checkpoint.queue)
        MediaItem(id: item.publicationId, title: item.title, album: 'Fbooks'),
    ];
    queue.add(items);
    mediaItem.add(items.isEmpty ? null : items[value.checkpoint.index]);
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          value.running ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (value.status) {
          SpeechPlaybackStatus.idle => AudioProcessingState.idle,
          SpeechPlaybackStatus.loading => AudioProcessingState.loading,
          SpeechPlaybackStatus.completed => AudioProcessingState.completed,
          SpeechPlaybackStatus.failed => AudioProcessingState.error,
          _ => AudioProcessingState.ready,
        },
        playing: value.running,
        queueIndex: items.isEmpty ? null : value.checkpoint.index,
        errorCode: value.error == null ? null : 1,
        errorMessage: value.error == null ? null : 'Read aloud unavailable',
      ),
    );
  }
}
