import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';

enum _MediaOwner { speech, audio, overlay }

class _MediaCommands {
  const _MediaCommands({
    required this.play,
    required this.pause,
    required this.stop,
    required this.next,
    required this.previous,
    required this.select,
    this.seek,
  });
  final Future<void> Function() play, pause, stop, next, previous;
  final Future<void> Function(int) select;
  final Future<void> Function(Duration)? seek;
}

/// TTS 与音频文件共用一个系统媒体会话，所有权切换先中断旧引擎。
class SystemSpeechMedia implements SpeechMedia, AudioMedia {
  SystemSpeechMedia({
    this.interruptSpeech,
    this.interruptAudio,
    this.interruptOverlay,
    bool? nativeMedia,
  }) : _nativeMedia =
           nativeMedia ??
           (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);
  final bool _nativeMedia;
  Future<void> Function()? interruptSpeech, interruptAudio, interruptOverlay;
  late final AudioMedia overlay = _OverlayMedia(this);
  _SharedAudioHandler? _handler;
  _MediaCommands? _speech, _audio, _overlay;
  SpeechPlayback? _speechState;
  AudioPlayback? _audioState, _overlayState;
  _MediaOwner? _owner, _requestedOwner;
  AudioSession? _session;
  Future<void>? _initialization;
  StreamSubscription<AudioInterruptionEvent>? _interruptions;
  StreamSubscription<void>? _noisy;
  Future<void> _activation = Future.value();
  int _request = 0;
  bool _closed = false;

  _MediaCommands? get _commands => _closed
      ? null
      : switch (_owner) {
          _MediaOwner.speech => _speech,
          _MediaOwner.audio => _audio,
          _MediaOwner.overlay => _overlay,
          null => null,
        };

  @override
  Future<void> initialize({
    required Future<void> Function() play,
    required Future<void> Function() pause,
    required Future<void> Function() stop,
    required Future<void> Function() next,
    required Future<void> Function() previous,
    required Future<void> Function(int) select,
  }) {
    _speech = _MediaCommands(
      play: play,
      pause: pause,
      stop: stop,
      next: next,
      previous: previous,
      select: select,
    );
    return _ensureInitialized();
  }

  @override
  Future<void> initializeAudio({
    required Future<void> Function() play,
    required Future<void> Function() pause,
    required Future<void> Function() stop,
    required Future<void> Function() next,
    required Future<void> Function() previous,
    required Future<void> Function(int) select,
    required Future<void> Function(Duration) seek,
  }) {
    _audio = _MediaCommands(
      play: play,
      pause: pause,
      stop: stop,
      next: next,
      previous: previous,
      select: select,
      seek: seek,
    );
    return _ensureInitialized();
  }

  Future<void> _ensureInitialized() async {
    try {
      await (_initialization ??= _initialize());
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _initialize() async {
    if (_nativeMedia && _handler == null) {
      _handler = await AudioService.init(
        builder: () => _SharedAudioHandler(() => _commands),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.github.vonhezhou.fbooks.speech',
          androidNotificationChannelName: 'Fbooks playback',
          androidNotificationIcon: 'drawable/ic_speech_notification',
          androidStopForegroundOnPause: false,
        ),
      );
    }
    if (_nativeMedia && (Platform.isAndroid || Platform.isIOS)) {
      final session = _session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());
      _interruptions ??= session.interruptionEventStream.listen((event) {
        if (event.begin && !_closed) {
          unawaited(_commands?.pause() ?? Future.value());
        }
      });
      _noisy ??= session.becomingNoisyEventStream.listen((_) {
        if (!_closed) unawaited(_commands?.pause() ?? Future.value());
      });
    }
  }

  @override
  Future<void> setActive(bool active) => _setActive(_MediaOwner.speech, active);
  @override
  Future<void> setAudioActive(bool active) =>
      _setActive(_MediaOwner.audio, active);

  Future<void> _setActive(_MediaOwner source, bool active) {
    if (_closed) return Future.value();
    if (!active && (_requestedOwner ?? _owner) != source) return Future.value();
    final request = ++_request;
    final pendingOwner = _requestedOwner;
    _requestedOwner = active ? source : _owner;
    Object? preemptionError;
    StackTrace? preemptionStack;
    final preemption = active && pendingOwner != null && pendingOwner != source
        ? _interruptSource(pendingOwner)
              .catchError((Object error, StackTrace stack) {
                preemptionError = error;
                preemptionStack = stack;
              })
        : null;
    _activation = _activation.catchError((Object _) {}).then((_) async {
      await preemption;
      if (_closed || request != _request) return;
      if (preemptionError != null) {
        Error.throwWithStackTrace(preemptionError!, preemptionStack!);
      }
      if (active) {
        final previous = _owner;
        // 先交接所有者，旧侧的停用回调会直接完成，避免两个命令队列互锁。
        _owner = source;
        if (previous != null &&
            previous != source &&
            previous != pendingOwner) {
          await _interruptSource(previous);
        }
        if (_closed || request != _request) return;
      } else if (_owner != source) {
        return;
      }
      final session = _session;
      if (session != null && !await session.setActive(active) && active) {
        throw StateError('Audio focus was denied');
      }
      _publish();
    });
    return _activation;
  }

  Future<void> pauseForChapterMedia() async {
    final active = _requestedOwner ?? _owner;
    if (active != null) await _interruptSource(active);
  }

  Future<void> _interruptSource(_MediaOwner owner) => switch (owner) {
    _MediaOwner.speech =>
      interruptSpeech?.call() ?? _speech?.pause() ?? Future.value(),
    _MediaOwner.audio =>
      interruptAudio?.call() ?? _audio?.pause() ?? Future.value(),
    _MediaOwner.overlay =>
      interruptOverlay?.call() ?? _overlay?.pause() ?? Future.value(),
  };

  void _publish() {
    if (_closed) return;
    if (_owner == _MediaOwner.speech) {
      if (_speechState case final value?) _handler?.updateSpeech(value);
    } else {
      final value = _owner == _MediaOwner.overlay ? _overlayState : _audioState;
      if (value != null) _handler?.updateAudio(value);
    }
  }

  @override
  void update(SpeechPlayback value) {
    _speechState = value;
    if (_owner == _MediaOwner.speech) _publish();
  }

  @override
  void updateAudio(AudioPlayback value) {
    _audioState = value;
    if (_owner == _MediaOwner.audio) _publish();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    ++_request;
    await _initialization?.catchError((Object _) {});
    await _interruptions?.cancel();
    await _noisy?.cancel();
    await _activation.catchError((Object _) {});
    await _session?.setActive(false);
    _handler?.playbackState.add(
      PlaybackState(processingState: AudioProcessingState.idle),
    );
  }
}

class _OverlayMedia implements AudioMedia {
  _OverlayMedia(this.parent);
  final SystemSpeechMedia parent;
  @override
  Future<void> initializeAudio({
    required Future<void> Function() play,
    required Future<void> Function() pause,
    required Future<void> Function() stop,
    required Future<void> Function() next,
    required Future<void> Function() previous,
    required Future<void> Function(int) select,
    required Future<void> Function(Duration) seek,
  }) {
    parent._overlay = _MediaCommands(
      play: play,
      pause: pause,
      stop: stop,
      next: next,
      previous: previous,
      select: select,
      seek: seek,
    );
    return parent._ensureInitialized();
  }

  @override
  Future<void> setAudioActive(bool active) =>
      parent._setActive(_MediaOwner.overlay, active);
  @override
  void updateAudio(AudioPlayback value) {
    parent._overlayState = value;
    if (parent._owner == _MediaOwner.overlay) parent._publish();
  }
}

class _SharedAudioHandler extends BaseAudioHandler {
  _SharedAudioHandler(this.commands);
  final _MediaCommands? Function() commands;
  @override
  Future<void> play() async => commands()?.play();
  @override
  Future<void> pause() async => commands()?.pause();
  @override
  Future<void> stop() async => commands()?.stop();
  @override
  Future<void> skipToNext() async => commands()?.next();
  @override
  Future<void> skipToPrevious() async => commands()?.previous();
  @override
  Future<void> skipToQueueItem(int index) async => commands()?.select(index);
  @override
  Future<void> seek(Duration position) async =>
      commands()?.seek?.call(position);
  @override
  Future<void> onTaskRemoved() => pause();
  @override
  Future<void> onNotificationDeleted() => stop();

  List<MediaControl> _controls(bool running) => [
    MediaControl.skipToPrevious,
    running ? MediaControl.pause : MediaControl.play,
    MediaControl.skipToNext,
    MediaControl.stop,
  ];

  void updateSpeech(SpeechPlayback value) {
    final items = [
      for (final item in value.checkpoint.queue)
        MediaItem(id: item.publicationId, title: item.title, album: 'Fbooks'),
    ];
    queue.add(items);
    mediaItem.add(items.isEmpty ? null : items[value.checkpoint.index]);
    playbackState.add(
      PlaybackState(
        controls: _controls(value.running),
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

  void updateAudio(AudioPlayback value) {
    final items = [
      for (final track in value.tracks)
        MediaItem(
          id: 'audio:${track.id}',
          title: track.title,
          album: value.bookTitle,
          duration: track.duration,
        ),
    ];
    final index = value.tracks.indexWhere(
      (track) => track.id == value.track?.id,
    );
    queue.add(items);
    mediaItem.add(
      index < 0 ? null : items[index].copyWith(duration: value.duration),
    );
    playbackState.add(
      PlaybackState(
        controls: _controls(value.running),
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: value.canSeek ? const {MediaAction.seek} : const {},
        updatePosition: value.position,
        bufferedPosition: value.duration,
        speed: value.rate,
        processingState: switch (value.status) {
          AudioPlaybackStatus.idle => AudioProcessingState.idle,
          AudioPlaybackStatus.loading => AudioProcessingState.loading,
          AudioPlaybackStatus.completed => AudioProcessingState.completed,
          AudioPlaybackStatus.failed => AudioProcessingState.error,
          _ => AudioProcessingState.ready,
        },
        playing: value.running,
        queueIndex: index < 0 ? null : index,
        errorCode: value.error == null ? null : 1,
        errorMessage: value.error == null ? null : 'Audio unavailable',
      ),
    );
  }
}
