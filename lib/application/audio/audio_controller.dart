import 'dart:async';

import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:logging/logging.dart';

class AudioController {
  AudioController({
    required this.engine,
    required this.tracks,
    required this.selection,
    required this.inspector,
    required this.publications,
    required this.media,
    this.onProgressSaved,
  }) {
    _events = engine.changes.listen(_engineChanged);
  }
  final AudioEngine engine;
  final AudioTrackRepository tracks;
  final AudioSelectionRepository selection;
  final AudioFileInspector inspector;
  final PublicationRepository publications;
  final AudioMedia media;
  final void Function(String publicationId)? onProgressSaved;
  final _changes = StreamController<AudioPlayback>.broadcast(sync: true);
  AudioPlayback _state = const AudioPlayback();
  AudioPlayback get state => _state;
  Stream<AudioPlayback> get changes => _changes.stream;
  late final StreamSubscription<AudioEngineState> _events;
  StreamSubscription<List<AudioTrack>>? _trackWatch;
  Future<void>? _initialization;
  Future<void> _commands = Future.value();
  Future<void> _writes = Future.value();
  Timer? _pendingSave;
  int _epoch = 0;
  bool _ready = false;
  String? _loadedTrackId;
  bool _closed = false;
  bool _closing = false;
  Future<void>? _closure;

  bool _valid(int token) => !_closed && !_closing && token == _epoch;
  void _emit(
    AudioPlaybackStatus status, {
    AudioTrack? track,
    List<AudioTrack>? queue,
    String? bookTitle,
    Duration? position,
    Duration? duration,
    double? rate,
    bool? canSeek,
    Object? error,
  }) {
    if (_closed) return;
    _state = AudioPlayback(
      track: track ?? _state.track,
      tracks: queue ?? _state.tracks,
      bookTitle: bookTitle ?? _state.bookTitle,
      position: position ?? _state.position,
      duration: duration ?? _state.duration,
      rate: rate ?? _state.rate,
      status: status,
      canSeek: canSeek ?? _state.canSeek,
      error: error,
    );
    _changes.add(_state);
    media.updateAudio(_state);
  }

  Future<void> initialize() => _initialization ??= (() async {
    try {
      final id = await selection.load();
      final track = id == null ? null : await tracks.find(id);
      if (_closed || track == null) return;
      final book = await publications.findById(track.publicationId);
      final canSeek = await _canSeek(track);
      if (_closed) return;
      _emit(
        AudioPlaybackStatus.paused,
        track: track,
        queue: await tracks.list(track.publicationId),
        bookTitle: book?.title ?? track.title,
        position: track.position,
        duration: track.duration,
        rate: track.rate,
        canSeek: canSeek,
      );
      _watch(track);
    } catch (error) {
      _emit(AudioPlaybackStatus.failed, error: error);
      _initialization = null;
    }
  })();

  Future<void> _command(Future<void> Function(int) action) {
    if (_closing || _closed) return Future.value();
    final token = ++_epoch;
    _ready = false;
    _pendingSave?.cancel();
    _commands = _commands.catchError((Object _) {}).then((_) async {
      if (_closed) return;
      try {
        await initialize();
        await engine.pause();
        if (!_valid(token)) return;
        await action(token);
      } catch (error) {
        if (_valid(token)) await _fail(error);
      }
    });
    return _commands;
  }

  Future<void> _save() {
    final value = _state;
    final track = value.track;
    if (track == null) return _writes;
    _writes = _writes.catchError((Object _) {}).then((_) async {
      var position = value.position;
      var duration = value.duration;
      if (!value.canSeek) {
        final stored = await tracks.find(track.id);
        if (stored != null && stored.revision == track.revision) {
          // 从头播放的实时钟不能覆盖旧续播点；听过旧位置后才推进记录。
          if (stored.position > position) position = stored.position;
          if (stored.duration > duration) duration = stored.duration;
        }
      }
      await tracks.saveProgress(
        track.id,
        revision: track.revision,
        position: position,
        duration: duration,
        rate: value.rate,
      );
      // 播放浮层可在书库内保存进度，成功写入后再刷新对应书籍的缓存。
      onProgressSaved?.call(track.publicationId);
    });
    return _writes;
  }

  Future<void> preparePublication(String publicationId) async {
    await initialize();
    if (_state.track?.publicationId == publicationId) return;
    await _command((token) async {
      await _captureProgress();
      final book = await publications.findById(publicationId);
      final queue = await tracks.list(publicationId);
      if (!_valid(token)) return;
      if (book == null || queue.isEmpty) {
        throw StateError('Audio publication has no playable tracks');
      }
      final track = await tracks.resumeTrack(publicationId) ?? queue.first;
      final canSeek = await _canSeek(track);
      if (!_valid(token)) return;
      _emit(
        AudioPlaybackStatus.paused,
        track: track,
        queue: queue,
        bookTitle: book.title,
        position: track.position,
        duration: track.duration,
        rate: track.rate,
        canSeek: canSeek,
      );
      await selection.save(track.id);
      _watch(track);
      await media.setAudioActive(false);
    });
  }

  Future<void> select(String id, {bool fromStart = false}) =>
      _command((token) async {
        await _captureProgress();
        final track = await tracks.find(id);
        if (!_valid(token)) return;
        if (track == null) throw StateError('Audio track missing');
        final book = await publications.findById(track.publicationId);
        final queue = await tracks.list(track.publicationId);
        final canSeek = await _canSeek(track);
        if (!_valid(token)) return;
        if (book == null) throw StateError('Audio publication missing');
        _emit(
          AudioPlaybackStatus.loading,
          track: track,
          queue: queue,
          bookTitle: book.title,
          position: fromStart ? Duration.zero : track.position,
          duration: track.duration,
          rate: track.rate,
          canSeek: canSeek,
        );
        if (fromStart) _loadedTrackId = null;
        _watch(track);
        await selection.save(id);
        if (_valid(token)) await _play(token);
      });

  Future<void> play() => _command(_play);

  Future<bool> _canSeek(AudioTrack track) async =>
      track.location == null ||
      await inspector.supportsSeeking(track.location!);

  Future<void> _play(int token) async {
    final id = _state.track?.id;
    if (id == null) return;
    final current = await tracks.find(id);
    if (!_valid(token)) return;
    if (current == null || current.location == null) {
      throw StateError(
        'Audio file missing. Import the original audio again to repair it.',
      );
    }
    _emit(AudioPlaybackStatus.loading);
    final revision = await inspector.revision(current.location!);
    if (!_valid(token)) return;
    if (revision != current.revision) {
      throw StateError(
        'Audio content changed. Import the replacement as a new track.',
      );
    }
    if (_state.track?.revision != current.revision) {
      _loadedTrackId = null;
      _emit(
        AudioPlaybackStatus.loading,
        track: current,
        position: current.position,
        duration: current.duration,
      );
      _watch(current);
    }
    final canSeek = await _canSeek(current);
    if (!_valid(token)) return;
    _emit(AudioPlaybackStatus.loading, canSeek: canSeek);
    final currentPosition = _state.track?.revision == current.revision
        ? _state.position
        : current.position;
    final currentDuration = _state.track?.revision == current.revision
        ? _state.duration
        : current.duration;
    final reuse =
        !canSeek &&
        _loadedTrackId == current.id &&
        !engine.state.completed &&
        engine.state.position < engine.state.duration;
    final start = reuse
        ? engine.state.position
        : !canSeek || currentPosition >= currentDuration
        ? Duration.zero
        : currentPosition;
    if (!reuse) _loadedTrackId = null;
    final duration = reuse
        ? engine.state.duration
        : await engine.load(current.location!, start);
    if (!_valid(token)) return;
    _loadedTrackId = current.id;
    await engine.setRate(_state.rate);
    await media.initializeAudio(
      play: play,
      pause: pause,
      stop: stop,
      next: next,
      previous: previous,
      select: (index) async {
        if (index >= 0 && index < _state.tracks.length) {
          await select(_state.tracks[index].id);
        }
      },
      seek: seek,
    );
    if (!_valid(token)) return;
    await media.setAudioActive(true);
    if (!_valid(token)) return;
    _emit(
      AudioPlaybackStatus.paused,
      track: current,
      position: start > duration ? duration : start,
      duration: duration,
    );
    await _save();
    if (!_valid(token)) return;
    _ready = true;
    await engine.play();
    if (_valid(token)) _emit(AudioPlaybackStatus.playing);
  }

  Future<void> _captureProgress() async {
    final id = _state.track?.id;
    if (id == null) return;
    final stored = await tracks.find(id);
    if (stored == null || stored.revision != _state.track?.revision) return;
    final latest = engine.state;
    // 尚未加载的恢复记录保留数据库位置。
    if (_loadedTrackId == _state.track?.id && latest.duration > Duration.zero) {
      _emit(
        AudioPlaybackStatus.paused,
        position: Duration(
          milliseconds: latest.position.inMilliseconds.clamp(
            0,
            latest.duration.inMilliseconds,
          ),
        ),
        duration: latest.duration,
      );
    }
    await _save();
  }

  Future<void> pause() => _command((_) async {
    await _captureProgress();
    _emit(AudioPlaybackStatus.paused);
    await media.setAudioActive(false);
  });

  /// 媒体所有权切换使用独立中断，避免两个命令队列互相等待。
  Future<void> interrupt() async {
    ++_epoch;
    _ready = false;
    _pendingSave?.cancel();
    await engine.pause();
    if (_closed) return;
    await _captureProgress();
    if (_state.track != null) _emit(AudioPlaybackStatus.paused);
    await media.setAudioActive(false);
  }

  Future<void> seek(Duration position) {
    final resume = _state.status == AudioPlaybackStatus.playing;
    return _command((token) async {
      if (_state.track == null) return;
      if (!_state.canSeek) {
        // 系统媒体仍可能发送旧的跳转命令，不能伪造位置或写回请求值。
        _ready = _loadedTrackId == _state.track?.id;
        if (resume && _ready) await engine.play();
        return;
      }
      final target = Duration(
        milliseconds: position.inMilliseconds.clamp(
          0,
          _state.duration.inMilliseconds,
        ),
      );
      if (_loadedTrackId == _state.track?.id) {
        // 跳转前结束当前收听区间，目标位置不计入这段播放。
        if (resume) {
          _emit(AudioPlaybackStatus.paused, position: engine.state.position);
        }
        await engine.seek(target);
      }
      final ended = target >= _state.duration;
      _emit(
        ended ? AudioPlaybackStatus.completed : AudioPlaybackStatus.paused,
        position: target,
      );
      await _save();
      if (!_valid(token)) return;
      if (resume && !ended) {
        await _play(token);
      } else {
        await media.setAudioActive(false);
      }
    });
  }

  Future<void> setRate(double rate) {
    final resume = _state.status == AudioPlaybackStatus.playing;
    return _command((token) async {
      if (!rate.isFinite || rate < .5 || rate > 3) {
        throw ArgumentError('Invalid audio rate');
      }
      await _captureProgress();
      _emit(AudioPlaybackStatus.paused, rate: rate);
      await _save();
      if (!_valid(token)) return;
      if (resume) {
        await _play(token);
      } else {
        await media.setAudioActive(false);
      }
    });
  }

  Future<void> next() => _skip(1);
  Future<void> previous() => _skip(-1);
  Future<void> _skip(int delta) async {
    final index =
        _state.tracks.indexWhere((track) => track.id == _state.track?.id) +
        delta;
    if (index >= 0 && index < _state.tracks.length) {
      await select(_state.tracks[index].id);
    }
  }

  Future<void> stop() => _command((_) async {
    await _captureProgress();
    await media.setAudioActive(false);
    await selection.save(null);
    final watch = _trackWatch;
    _trackWatch = null;
    // 进度和选择已保存，先关闭播放状态；存储监听的异步清理不阻塞浮层消失。
    _state = const AudioPlayback();
    _emit(AudioPlaybackStatus.idle);
    await watch?.cancel();
  });

  void _engineChanged(AudioEngineState value) {
    if (!_ready || _closed || _state.track == null) return;
    if (value.error != null) {
      _ready = false;
      unawaited(_fail(value.error!));
      return;
    }
    final duration = value.duration > Duration.zero
        ? value.duration
        : _state.duration;
    final position = Duration(
      milliseconds: value.position.inMilliseconds.clamp(
        0,
        duration.inMilliseconds,
      ),
    );
    _emit(
      value.completed
          ? AudioPlaybackStatus.completed
          : value.playing
          ? AudioPlaybackStatus.playing
          : AudioPlaybackStatus.paused,
      position: position,
      duration: duration,
    );
    if (value.completed) {
      _ready = false;
      unawaited(_completed(_epoch));
    } else if (_pendingSave?.isActive != true) {
      final token = _epoch;
      _pendingSave = Timer(const Duration(seconds: 2), () {
        unawaited(
          _save().catchError((Object error) async {
            if (_valid(token)) await _fail(error);
          }),
        );
      });
    }
  }

  Future<void> _completed(int token) async {
    try {
      await _save();
      if (!_valid(token)) return;
      final index = _state.tracks.indexWhere(
        (track) => track.id == _state.track?.id,
      );
      if (index + 1 < _state.tracks.length) {
        await select(_state.tracks[index + 1].id);
      } else {
        await media.setAudioActive(false);
      }
    } catch (error) {
      if (_valid(token)) await _fail(error);
    }
  }

  void _watch(AudioTrack track) {
    unawaited(_trackWatch?.cancel());
    _trackWatch = tracks
        .watch(track.publicationId)
        .listen(
          (items) {
            if (_closed ||
                _state.track?.id != track.id ||
                _state.track?.revision != track.revision) {
              return;
            }
            if (!items.any(
              (item) => item.id == track.id && item.revision == track.revision,
            )) {
              _ready = false;
              ++_epoch;
              unawaited(_fail(StateError('Audio track was removed')));
            } else if (items.map((item) => item.id).join('|') !=
                _state.tracks.map((item) => item.id).join('|')) {
              _emit(_state.status, queue: items, error: _state.error);
            }
          },
          onError: (Object error) {
            if (!_closed) unawaited(_fail(error));
          },
        );
  }

  Future<void> _fail(Object error) async {
    final token = _epoch;
    _ready = false;
    _pendingSave?.cancel();
    await engine.pause();
    if (!_valid(token)) return;
    _emit(AudioPlaybackStatus.failed, error: error);
    await media.setAudioActive(false);
  }

  Future<void> close() => _closure ??= _close();

  Future<void> _close() async {
    _closing = true;
    ++_epoch;
    _ready = false;
    _pendingSave?.cancel();
    await engine.pause();
    await _commands.catchError((Object _) {});
    try {
      await _captureProgress();
    } catch (error, stack) {
      Logger('AudioPlayback').warning(
        'Unable to save final audio progress',
        error.runtimeType,
        stack,
      );
    }
    await media.setAudioActive(false);
    _closed = true;
    await _trackWatch?.cancel();
    await _events.cancel();
    await engine.close();
    await _changes.close();
  }
}
