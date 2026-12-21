import 'dart:async';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/speech/speech_passage.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';

abstract interface class SpeechMedia {
  Future<void> initialize({
    required Future<void> Function() play,
    required Future<void> Function() pause,
    required Future<void> Function() stop,
    required Future<void> Function() next,
    required Future<void> Function() previous,
    required Future<void> Function(int) select,
  });
  void update(SpeechPlayback value);
  Future<void> setActive(bool active);
  Future<void> close();
}

class SpeechController {
  SpeechController({
    required this.engine,
    this.onlineEngine,
    required this.repository,
    required this.publications,
    required this.sessions,
    this.media,
    this.closeMediaOnDispose = true,
  });
  final SpeechEngine engine;
  final SpeechEngine? onlineEngine;
  bool _online = false;
  bool get online => _online;
  String? _onlineVoice;
  String? get selectedVoice =>
      online ? _onlineVoice : _state.checkpoint.voiceId;
  SpeechEngine get _activeEngine => online ? onlineEngine! : engine;
  final SpeechPlaybackRepository repository;
  final PublicationRepository publications;
  final FlowReadingSessionFactory sessions;
  final SpeechMedia? media;
  final bool closeMediaOnDispose;
  final _changes = StreamController<SpeechPlayback>.broadcast(sync: true);
  SpeechPlayback _state = const SpeechPlayback();
  SpeechPlayback get state => _state;
  Stream<SpeechPlayback> get changes => _changes.stream;
  Future<void>? _initialization;
  Future<void> _commands = Future.value();
  Future<void> _writes = Future.value();
  int _epoch = 0;
  bool _closed = false;
  bool follow = true;
  void setFollow(bool value) {
    follow = value;
    _emit(_state.status);
  }

  void _emit(SpeechPlaybackStatus status, {String? passage, Object? error}) {
    if (_closed) return;
    _state = SpeechPlayback(
      checkpoint: _state.checkpoint,
      voices: _state.voices,
      status: status,
      passage: passage ?? _state.passage,
      error: error,
    );
    _changes.add(_state);
    media?.update(_state);
  }

  void _checkpoint(SpeechCheckpoint checkpoint) {
    _state = SpeechPlayback(
      checkpoint: checkpoint,
      voices: _state.voices,
      status: _state.status,
      passage: _state.passage,
    );
  }

  Future<void> initialize() => _initialization ??= _restore();
  Future<void> _restore() async {
    try {
      _checkpoint(await repository.load());
      _emit(
        _state.current == null
            ? SpeechPlaybackStatus.idle
            : SpeechPlaybackStatus.paused,
      );
    } catch (error) {
      _emit(SpeechPlaybackStatus.failed, error: error);
    }
  }

  Future<void> _save() {
    final value = _state.checkpoint;
    _writes = _writes
        .catchError((Object _) {})
        .then((_) => repository.save(value));
    return _writes;
  }

  Future<void> _command(Future<void> Function(int) action) {
    final token = ++_epoch;
    _commands = _commands.catchError((Object _) {}).then((_) async {
      if (_closed) return;
      try {
        await initialize();
        await _activeEngine.stop();
        if (!_valid(token)) return;
        await action(token);
      } catch (error) {
        if (_valid(token)) {
          _emit(SpeechPlaybackStatus.failed, error: error);
          await media?.setActive(false);
        }
      }
    });
    return _commands;
  }

  bool _valid(int token) => !_closed && token == _epoch;

  Future<void> add(SpeechQueueItem item, {bool play = false}) => _command((
    token,
  ) async {
    final wasRunning = _state.running;
    final items = [..._state.checkpoint.queue];
    final existing = items.indexWhere(
      (value) => value.publicationId == item.publicationId,
    );
    if (existing < 0) {
      items.add(item);
    } else if (play) {
      items[existing] = item;
    }
    final old = _state.checkpoint;
    _checkpoint(
      SpeechCheckpoint(
        queue: List.unmodifiable(items),
        index: play ? (existing < 0 ? items.length - 1 : existing) : old.index,
        voiceId: old.voiceId,
        rate: old.rate,
      ),
    );
    await _save();
    _emit(SpeechPlaybackStatus.paused, passage: '');
    if ((play || wasRunning) && _valid(token)) {
      _launch(token);
    } else {
      await media?.setActive(false);
    }
  });

  Future<void> play() => _command((token) async {
    if (_state.current != null) _launch(token);
  });

  Future<void> pause() => _command((_) async {
    _emit(SpeechPlaybackStatus.paused);
    await media?.setActive(false);
    await _save();
  });

  Future<void> stop() => _command((_) async {
    _checkpoint(
      SpeechCheckpoint(
        voiceId: _state.checkpoint.voiceId,
        rate: _state.checkpoint.rate,
      ),
    );
    _emit(SpeechPlaybackStatus.idle, passage: '');
    await media?.setActive(false);
    await _save();
  });

  Future<void> select(int index) => _command((token) async {
    if (index < 0 || index >= _state.checkpoint.queue.length) return;
    final old = _state.checkpoint;
    _checkpoint(
      SpeechCheckpoint(
        queue: old.queue,
        index: index,
        voiceId: old.voiceId,
        rate: old.rate,
      ),
    );
    await _save();
    if (_valid(token)) _launch(token);
  });

  // 线上授权只在本次运行中有效，检查点始终保存系统语音。
  Future<void> setOnline(bool enabled) => _command((token) async {
    if (enabled && onlineEngine == null) {
      throw StateError('Online speech unavailable');
    }
    await media?.setActive(false);
    if (!_valid(token)) return;
    _online = enabled;
    _state = SpeechPlayback(checkpoint: _state.checkpoint);
    _emit(
      _state.current == null
          ? SpeechPlaybackStatus.idle
          : SpeechPlaybackStatus.paused,
    );
    await _save();
    if (enabled && _valid(token)) unawaited(_loadOnlineVoices(token));
  });

  Future<void> _loadOnlineVoices(int token) async {
    try {
      final voices = await onlineEngine!.initialize();
      if (!_valid(token)) return;
      if (voices.isEmpty) throw StateError('No online voices');
      _state = SpeechPlayback(
        checkpoint: _state.checkpoint,
        status: _state.status,
        voices: List.unmodifiable(voices),
      );
      _emit(_state.status);
    } catch (error) {
      if (_valid(token)) _emit(SpeechPlaybackStatus.failed, error: error);
    }
  }

  Future<void> configure({String? voiceId, double? rate}) =>
      _command((_) async {
        if (rate != null && (!rate.isFinite || rate < .1 || rate > 1)) {
          throw ArgumentError('Invalid speech rate');
        }
        if (online && voiceId != null) _onlineVoice = voiceId;
        final old = _state.checkpoint;
        _checkpoint(
          SpeechCheckpoint(
            queue: old.queue,
            index: old.index,
            voiceId: online ? old.voiceId : voiceId ?? old.voiceId,
            rate: rate ?? old.rate,
          ),
        );
        _emit(SpeechPlaybackStatus.paused);
        await media?.setActive(false);
        await _save();
      });

  Future<void> next() => _move(1);
  Future<void> previous() => _move(-1);
  Future<void> _move(int direction) => _command((token) async {
    if (_state.current == null) return;
    await _withSession(token, (session) async {
      final current = _state.current!;
      final (chapter, offset) = _resolveChapter(session, current.locator);
      final loaded = await session.loadChapter(chapter);
      if (!_valid(token)) return;
      final savedRange = current.locator.textRange;
      if (savedRange != null &&
          FlowTextIndex(loaded).validate(savedRange) !=
              TextRangeStatus.resolved) {
        throw StateError('Speech text changed. Start again from the reader.');
      }
      final passages = speechPassages(loaded);
      final found = passages.indexWhere(
        (p) => p.locator.textRange!.end > offset,
      );
      final target = (found < 0 ? passages.length : found) + direction;
      if (target >= 0 && target < passages.length) {
        _at(passages[target].locator);
      } else {
        var adjacent = chapter + direction;
        while (adjacent >= 0 && adjacent < session.document.chapters.length) {
          final other = speechPassages(await session.loadChapter(adjacent));
          if (!_valid(token)) return;
          if (other.isNotEmpty) {
            _at((direction < 0 ? other.last : other.first).locator);
            break;
          }
          adjacent += direction;
        }
        if (adjacent >= session.document.chapters.length) {
          await _advanceBook(token);
          return;
        }
      }
      await _save();
    });
    if (_valid(token) && _state.status != SpeechPlaybackStatus.completed) {
      _launch(token);
    }
  });

  (int, int) _resolveChapter(
    FlowReadingSession session,
    TextOffsetLocator locator,
  ) {
    final key = locator.textRange?.chapterKey ?? locator.chapterId;
    final matched = session.document.chapters.indexWhere(
      (c) => (c.sourceKey ?? 'chapter:${c.index}') == key,
    );
    if (key != null && matched < 0) throw StateError('Speech chapter changed');
    final chapter = matched < 0 ? locator.chapterIndex : matched;
    if (chapter >= session.document.chapters.length) {
      throw StateError('Speech chapter missing');
    }
    return (chapter, locator.textRange?.start ?? 0);
  }

  void _at(TextOffsetLocator locator) {
    final old = _state.checkpoint;
    final items = [...old.queue];
    items[old.index] = items[old.index].at(locator);
    _checkpoint(
      SpeechCheckpoint(
        queue: List.unmodifiable(items),
        index: old.index,
        voiceId: old.voiceId,
        rate: old.rate,
      ),
    );
  }

  Future<void> _withSession(
    int token,
    Future<void> Function(FlowReadingSession) use,
  ) async {
    final current = _state.current;
    if (current == null) return;
    final publication = await publications.findById(current.publicationId);
    if (!_valid(token)) return;
    if (publication == null) throw StateError('Speech publication missing');
    final session = await sessions.open(publication);
    try {
      if (_valid(token)) await use(session);
    } finally {
      await session.close();
    }
  }

  void _launch(int token) {
    _emit(SpeechPlaybackStatus.loading);
    unawaited(
      _run(token).catchError((Object error) async {
        if (_valid(token)) {
          _emit(SpeechPlaybackStatus.failed, error: error);
          await media?.setActive(false);
        }
      }),
    );
  }

  Future<void> _run(int token) async {
    final voices = await _activeEngine.initialize();
    if (!_valid(token)) return;
    if (voices.isEmpty) throw StateError('No speech voices available');
    _state = SpeechPlayback(
      checkpoint: _state.checkpoint,
      status: _state.status,
      voices: List.unmodifiable(voices),
    );
    await media?.initialize(
      play: play,
      pause: pause,
      stop: stop,
      next: next,
      previous: previous,
      select: select,
    );
    if (!_valid(token)) return;
    await media?.setActive(true);
    if (!_valid(token)) return;
    while (_valid(token) && _state.current != null) {
      await _withSession(token, (session) async {
        final locator = _state.current!.locator;
        final (firstChapter, firstOffset) = _resolveChapter(session, locator);
        for (
          var chapter = firstChapter;
          chapter < session.document.chapters.length;
          chapter++
        ) {
          final loaded = await (session is FlowSearchReadingSession
              ? (session as FlowSearchReadingSession).loadSearchChapter(chapter)
              : session.loadChapter(chapter));
          if (!_valid(token)) return;
          if (chapter == firstChapter &&
              locator.textRange != null &&
              FlowTextIndex(loaded).validate(locator.textRange!) !=
                  TextRangeStatus.resolved) {
            throw StateError(
              'Speech text changed. Start again from the reader.',
            );
          }
          for (final passage in speechPassages(loaded)) {
            if (chapter == firstChapter &&
                passage.locator.textRange!.end <= firstOffset) {
              continue;
            }
            if (!_valid(token)) return;
            _at(passage.locator);
            await _save();
            if (!_valid(token)) return;
            _emit(SpeechPlaybackStatus.playing, passage: passage.text);
            final selected = selectedVoice;
            final voice = selected == null
                ? voices.first
                : voices.where((v) => v.id == selected).firstOrNull;
            if (voice == null) {
              throw StateError('Selected voice unavailable');
            }
            final finished = await _activeEngine.speak(
              passage.text,
              voice,
              _state.checkpoint.rate,
            );
            if (!_valid(token)) return;
            if (!finished) throw StateError('Speech was interrupted');
            final range = passage.locator.textRange!;
            _at(
              TextOffsetLocator(
                chapterIndex: chapter,
                offset: 0,
                chapterId: passage.locator.chapterId,
                textRange: TextRange(
                  chapterKey: range.chapterKey,
                  revision: range.revision,
                  start: range.end,
                  end: range.end,
                ),
              ),
            );
            await _save();
          }
        }
      });
      if (!_valid(token)) return;
      await _advanceBook(token);
      if (_state.status == SpeechPlaybackStatus.completed) return;
    }
  }

  Future<void> _advanceBook(int token) async {
    final old = _state.checkpoint;
    if (old.index + 1 >= old.queue.length) {
      _emit(SpeechPlaybackStatus.completed, passage: '');
      await media?.setActive(false);
    } else {
      _checkpoint(
        SpeechCheckpoint(
          queue: old.queue,
          index: old.index + 1,
          voiceId: old.voiceId,
          rate: old.rate,
        ),
      );
      _emit(SpeechPlaybackStatus.loading, passage: '');
    }
    if (_valid(token)) await _save();
  }

  /// 共享媒体会话切换时直接失效旧任务，避免等待相互嵌套的播放命令。
  Future<void> interrupt() async {
    ++_epoch;
    await _activeEngine.stop();
    if (_closed) return;
    if (_state.current != null) _emit(SpeechPlaybackStatus.paused);
    await media?.setActive(false);
    await _save();
  }

  Future<void> close() async {
    _closed = true;
    ++_epoch;
    await _commands;
    await _activeEngine.stop();
    await _writes.catchError((Object _) {});
    if (closeMediaOnDispose) {
      await media?.close();
    } else {
      media?.update(const SpeechPlayback());
      await media?.setActive(false);
    }
    await _changes.close();
  }
}
