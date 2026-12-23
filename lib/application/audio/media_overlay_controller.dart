import 'package:fbooks/domain/publication/publication_asset.dart';

import 'dart:async';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:logging/logging.dart';

class MediaOverlayController {
  MediaOverlayController({
    required this.engine,
    required this.inspector,
    required this.progress,
    required this.publications,
    required this.sessions,
    required this.media,
    required this.cacheRoot,
  }) {
    _events = engine.changes.listen(_engineChanged);
  }
  final AudioEngine engine;
  final AudioFileInspector inspector;
  final MediaOverlayProgressRepository progress;
  final PublicationRepository publications;
  final FlowReadingSessionFactory sessions;
  final AudioMedia media;
  final Future<Uri> Function() cacheRoot;
  final _changes = StreamController<MediaOverlayPlayback>.broadcast(sync: true);
  MediaOverlayPlayback _state = const MediaOverlayPlayback();
  MediaOverlayPlayback get state => _state;
  Stream<MediaOverlayPlayback> get changes => _changes.stream;
  late final StreamSubscription<AudioEngineState> _events;
  FlowReadingSession? _session;
  Uri? _sourceUri;
  final _durations = <String, Duration>{};
  MediaOverlayCheckpoint? _checkpoint;
  Future<void>? _initialization, _closure;
  Future<void> _commands = Future.value(), _writes = Future.value();
  Timer? _pendingSave;
  int _epoch = 0;
  int? _loadedCue;
  int _lastLoadedCue = 0;
  Duration _clipEnd = Duration.zero;
  bool _ready = false, _closing = false, _closed = false;
  bool _valid(int token) => !_closing && !_closed && token == _epoch;

  void _emit(
    AudioPlaybackStatus status, {
    String? publicationId,
    String? title,
    MediaOverlayPlan? plan,
    int? cueIndex,
    Duration? position,
    Duration? end,
    double? rate,
    bool? follow,
    Object? error,
  }) {
    if (_closed) return;
    _state = MediaOverlayPlayback(
      publicationId: publicationId ?? _state.publicationId,
      title: title ?? _state.title,
      plan: plan ?? _state.plan,
      cueIndex: cueIndex ?? _state.cueIndex,
      position: position ?? _state.position,
      end: end ?? _state.end,
      rate: rate ?? _state.rate,
      follow: follow ?? _state.follow,
      status: status,
      error: error,
    );
    _changes.add(_state);
    final cue = _state.cue;
    final duration = cue == null || _state.end <= cue.begin
        ? Duration.zero
        : _state.end - cue.begin;
    final track = cue == null
        ? null
        : AudioTrack(
            id: 'overlay:${_state.cueIndex}',
            publicationId: _state.publicationId!,
            title: cue.text.isEmpty ? _state.title : cue.text,
            location: null,
            revision: _state.plan!.revision,
            duration: duration,
          );
    media.updateAudio(
      AudioPlayback(
        track: track,
        tracks: track == null ? const [] : [track],
        bookTitle: _state.title,
        position: cue == null ? Duration.zero : _state.position - cue.begin,
        duration: duration,
        rate: _state.rate,
        status: status,
        error: error,
      ),
    );
  }

  Future<void> initialize() => _initialization ??= (() async {
    try {
      final saved = await progress.load();
      if (_closed || saved == null) return;
      _checkpoint = saved;
      final book = await publications.findById(saved.publicationId);
      if (_closed) return;
      _emit(
        AudioPlaybackStatus.paused,
        publicationId: saved.publicationId,
        title: book?.title ?? saved.publicationId,
        cueIndex: saved.cueIndex,
        position: saved.position,
        rate: saved.rate,
        follow: saved.follow,
      );
    } catch (error) {
      _initialization = null;
      _emit(AudioPlaybackStatus.failed, error: error);
    }
  })();

  Future<void> _command(Future<void> Function(int) action) {
    if (_closing || _closed) return Future.value();
    final token = ++_epoch;
    _ready = false;
    _pendingSave?.cancel();
    _commands = _commands.catchError((Object _) {}).then((_) async {
      if (!_valid(token)) return;
      try {
        await initialize();
        await engine.pause();
        if (_valid(token)) await action(token);
      } catch (error) {
        if (_valid(token)) await _fail(error);
      }
    });
    return _commands;
  }

  Future<void> start(String publicationId, {bool fromStart = false}) =>
      _command((token) async {
        await _capture();
        final same = _state.publicationId == publicationId;
        if (!same || fromStart) {
          await _session?.close();
          _session = null;
          _durations.clear();
          _loadedCue = null;
          _checkpoint = fromStart ? null : await progress.load(publicationId);
          _state = MediaOverlayPlayback(
            publicationId: publicationId,
            cueIndex: _checkpoint?.cueIndex ?? 0,
            position: _checkpoint?.position ?? Duration.zero,
            rate: _checkpoint?.rate ?? _state.rate,
            follow: _checkpoint?.follow ?? _state.follow,
          );
        }
        await _open(token);
        if (_valid(token)) await _playCue(token);
      });

  Future<void> _open(int token) async {
    final id = _state.publicationId;
    if (id == null) return;
    _emit(AudioPlaybackStatus.loading);
    final book = await publications.findById(id);
    if (!_valid(token)) return;
    if (book == null || book.format != PublicationFormat.epub) {
      throw StateError('EPUB publication unavailable');
    }
    final sourceUri = book.assets
        .where((asset) => asset.kind.isReadableLocalFile)
        .firstOrNull
        ?.location;
    final current = _session;
    if (current is FlowMediaOverlayReadingSession &&
        _state.plan != null &&
        sourceUri == _sourceUri &&
        await (current as FlowMediaOverlayReadingSession)
            .isMediaOverlayCurrent()) {
      return;
    }
    if (!_valid(token)) return;
    await current?.close();
    _session = null;
    _loadedCue = null;
    _durations.clear();
    final session = await sessions.open(book);
    try {
      if (session is! FlowMediaOverlayReadingSession) {
        throw StateError('EPUB Media Overlays unavailable');
      }
      final plan = await (session as FlowMediaOverlayReadingSession)
          .loadMediaOverlay();
      if (!_valid(token)) {
        await session.close();
        return;
      }
      if (plan == null || plan.cues.isEmpty) {
        throw StateError('This EPUB has no Media Overlays');
      }
      final saved = _checkpoint;
      if (saved != null &&
          saved.publicationId == id &&
          saved.revision != plan.revision) {
        throw StateError(
          'EPUB content changed. Restart its narration to use the new timeline.',
        );
      }
      final index = _state.cueIndex;
      if (index >= plan.cues.length) {
        throw StateError('Saved narration cue is unavailable');
      }
      _session = session;
      _sourceUri = sourceUri;
      _emit(
        AudioPlaybackStatus.paused,
        title: book.title,
        plan: plan,
        position: saved == null ? plan.cues[index].begin : _state.position,
      );
    } catch (_) {
      await session.close();
      rethrow;
    }
  }

  Future<void> play() => _command((token) async {
    await _open(token);
    if (_valid(token)) await _playCue(token);
  });

  Duration? _cueEnd(MediaOverlayCue cue, Duration duration) {
    final end = cue.end ?? duration;
    if (cue.begin >= duration || end <= cue.begin) return null;
    if (end <= duration) return end;
    // 同一 M4A 在 iOS 上实测比容器时长短 50 ms，只向内裁剪资源尾端。
    final tolerance = cue.audioResource.toLowerCase().endsWith('.m4a')
        ? const Duration(milliseconds: 50)
        : const Duration(milliseconds: 1);
    return end - duration <= tolerance ? duration : null;
  }

  Future<void> _playCue(int token) async {
    final cue = _state.cue;
    final session = _session;
    if (cue == null || session is! FlowMediaOverlayReadingSession) return;
    _emit(AudioPlaybackStatus.loading);
    final file = await (session as FlowMediaOverlayReadingSession)
        .prepareOverlayAudio(cue.audioResource, await cacheRoot());
    if (!_valid(token)) return;
    final duration = _durations[cue.audioResource] ??= await inspector.inspect(
      file,
    );
    if (!_valid(token)) return;
    final declaredEnd = cue.end ?? duration;
    final end = _cueEnd(cue, duration);
    if (end == null) {
      throw StateError('Media Overlay interval exceeds the audio duration');
    }
    var position = _state.position;
    // 其他解码器保存的位置可能落在被裁掉的尾部。
    if (position > end && position <= declaredEnd) position = end;
    // 播放时钟按毫秒落盘，SMIL 小数边界可保留更高精度。
    if (position < cue.begin &&
        cue.begin - position < const Duration(milliseconds: 1)) {
      position = cue.begin;
    }
    if (position < cue.begin || position > end) {
      throw StateError('Saved narration position exceeds its audio interval');
    }
    final start = position == end ? cue.begin : position;
    // 同一资源中首尾相接的片段共用一次解码，间隙、重叠和未验证的区间仍分开加载。
    final cues = _state.plan!.cues;
    var last = _state.cueIndex;
    var clipEnd = end;
    while (last + 1 < cues.length && clipEnd < duration) {
      final next = cues[last + 1];
      if (next.audioResource != cue.audioResource || next.begin != clipEnd) {
        break;
      }
      final nextEnd = _cueEnd(next, duration);
      if (nextEnd == null) break;
      clipEnd = nextEnd;
      last++;
    }
    _loadedCue = null;
    await engine.load(file, start, clipStart: cue.begin, clipEnd: clipEnd);
    if (!_valid(token)) return;
    _loadedCue = _state.cueIndex;
    _lastLoadedCue = last;
    _clipEnd = clipEnd;
    await engine.setRate(_state.rate);
    await media.initializeAudio(
      play: play,
      pause: pause,
      stop: stop,
      next: nextCue,
      previous: previousCue,
      select: (index) =>
          index == 0 ? selectCue(_state.cueIndex) : Future.value(),
      seek: (position) => seek((_state.cue?.begin ?? Duration.zero) + position),
    );
    if (!_valid(token)) return;
    await media.setAudioActive(true);
    if (!_valid(token)) return;
    _emit(AudioPlaybackStatus.paused, position: start, end: end);
    await _save();
    if (!_valid(token)) return;
    _ready = true;
    await engine.play();
    if (_valid(token)) _emit(AudioPlaybackStatus.playing);
  }

  Future<void> _capture() async {
    if (_loadedCue == _state.cueIndex &&
        _state.cue != null &&
        _state.end > Duration.zero) {
      _reportPosition(AudioPlaybackStatus.paused, engine.state.position);
    }
    await _save();
  }

  Future<void> _save() {
    final plan = _state.plan;
    final id = _state.publicationId;
    if (id == null || plan == null) return _writes;
    final checkpoint = MediaOverlayCheckpoint(
      publicationId: id,
      revision: plan.revision,
      cueIndex: _state.cueIndex,
      position: _state.position,
      rate: _state.rate,
      follow: _state.follow,
    );
    _checkpoint = checkpoint;
    _writes = _writes
        .catchError((Object _) {})
        .then((_) => progress.save(checkpoint));
    return _writes;
  }

  Future<void> pause() => _command((_) async {
    await _capture();
    _emit(AudioPlaybackStatus.paused);
    await media.setAudioActive(false);
  });

  Future<void> interrupt() async {
    ++_epoch;
    _ready = false;
    _pendingSave?.cancel();
    await engine.pause();
    if (_closed) return;
    await _capture();
    if (_state.publicationId != null) _emit(AudioPlaybackStatus.paused);
    await media.setAudioActive(false);
  }

  Future<void> seek(Duration position) {
    final resume = _state.status == AudioPlaybackStatus.playing;
    return _command((token) async {
      final cue = _state.cue;
      if (cue == null || _state.end <= cue.begin) return;
      final target = Duration(
        microseconds: position.inMicroseconds.clamp(
          cue.begin.inMicroseconds,
          _state.end.inMicroseconds,
        ),
      );
      if (_loadedCue == _state.cueIndex) await engine.seek(target);
      _emit(
        target >= _state.end
            ? AudioPlaybackStatus.completed
            : AudioPlaybackStatus.paused,
        position: target,
      );
      await _save();
      if (!_valid(token)) return;
      if (resume && target < _state.end) {
        _ready = true;
        await engine.play();
        if (_valid(token)) _emit(AudioPlaybackStatus.playing);
      } else {
        await media.setAudioActive(false);
      }
    });
  }

  Future<void> setRate(double rate) {
    final resume = _state.status == AudioPlaybackStatus.playing;
    return _command((token) async {
      if (!rate.isFinite || rate < .5 || rate > 3) {
        throw ArgumentError('Invalid narration rate');
      }
      await _capture();
      _emit(AudioPlaybackStatus.paused, rate: rate);
      await _save();
      if (!_valid(token)) return;
      if (resume) {
        await _playCue(token);
      } else {
        await media.setAudioActive(false);
      }
    });
  }

  Future<void> setFollow(bool follow) async {
    await initialize();
    _emit(_state.status, follow: follow, error: _state.error);
    try {
      await _save();
    } catch (error) {
      await _fail(error);
    }
  }

  Future<void> nextCue() => selectCue(_state.cueIndex + 1);
  Future<void> previousCue() => selectCue(_state.cueIndex - 1);
  Future<void> selectCue(int index) {
    if (_state.plan == null || index < 0 || index >= _state.plan!.cues.length) {
      return Future.value();
    }
    return _command((token) async {
      await _capture();
      if (_session == null) await _open(token);
      if (!_valid(token)) return;
      final plan = _state.plan;
      if (plan == null || index < 0 || index >= plan.cues.length) return;
      _loadedCue = null;
      _emit(
        AudioPlaybackStatus.paused,
        cueIndex: index,
        position: plan.cues[index].begin,
        end: Duration.zero,
      );
      await _playCue(token);
    });
  }

  Future<void> stop() => _command((_) async {
    await _capture();
    await media.setAudioActive(false);
    await progress.save(null);
    await _session?.close();
    _session = null;
    _durations.clear();
    _loadedCue = null;
    _checkpoint = null;
    _state = const MediaOverlayPlayback();
    _emit(AudioPlaybackStatus.idle);
  });

  void _reportPosition(AudioPlaybackStatus status, Duration clock) {
    final cues = _state.plan!.cues;
    var index = _state.cueIndex;
    var end = _state.end;
    // 时钟回调可能跨过多个短句，暂停时也要按最新时钟保存对应的正文位置。
    while (index < _lastLoadedCue &&
        _state.position != _state.end &&
        (clock >= end || status == AudioPlaybackStatus.completed)) {
      index++;
      end = index == _lastLoadedCue ? _clipEnd : cues[index + 1].begin;
    }
    _loadedCue = index;
    _emit(
      status,
      cueIndex: index,
      end: end,
      position: Duration(
        microseconds: clock.inMicroseconds.clamp(
          cues[index].begin.inMicroseconds,
          end.inMicroseconds,
        ),
      ),
    );
  }

  void _engineChanged(AudioEngineState value) {
    if (!_ready || _closed || _state.cue == null) return;
    if (value.error != null) {
      _ready = false;
      unawaited(_fail(value.error!));
      return;
    }
    _reportPosition(
      value.completed
          ? AudioPlaybackStatus.completed
          : value.playing
          ? AudioPlaybackStatus.playing
          : AudioPlaybackStatus.paused,
      value.position,
    );
    if (value.completed) {
      _ready = false;
      final token = _epoch;
      unawaited(_advance(token));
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

  Future<void> _advance(int token) async {
    try {
      await _save();
      if (!_valid(token)) return;
      if (_state.cueIndex + 1 < _state.plan!.cues.length) {
        await nextCue();
      } else {
        await media.setAudioActive(false);
      }
    } catch (error) {
      if (_valid(token)) await _fail(error);
    }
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
      await _capture();
    } catch (error, stack) {
      Logger(
        'MediaOverlays',
      ).warning('Unable to save narration progress', error.runtimeType, stack);
    }
    await media.setAudioActive(false);
    _closed = true;
    await _events.cancel();
    await engine.close();
    await _session?.close();
    await _changes.close();
  }
}
