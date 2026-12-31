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
    Map<SpeechSource, SpeechEngine> onlineEngines = const {},
    required this.repository,
    required this.publications,
    required this.sessions,
    this.media,
    this.closeMediaOnDispose = true,
  }) : _engines = {...onlineEngines, SpeechSource.system: engine};
  final SpeechEngine engine;
  final Map<SpeechSource, SpeechEngine> _engines;
  SpeechSource _source = SpeechSource.system;
  SpeechSource? _pendingSource;
  SpeechSource get source => _source;
  bool get online => source != SpeechSource.system;
  bool hasSource(SpeechSource value) => _engines.containsKey(value);
  SpeechEngine get _activeEngine => _engines[source]!;

  // 线上授权与选中的音色仅在本次会话有效，最近使用记录按来源分别保存。
  final _onlineVoices = <SpeechSource, String>{};
  String? get selectedVoice =>
      online ? _onlineVoices[source] : _state.checkpoint.voiceId;
  List<String> get recentVoices => switch (source) {
    SpeechSource.system => _state.checkpoint.recentSystem,
    SpeechSource.edge => _state.checkpoint.recentEdge,
    SpeechSource.mimo => _state.checkpoint.recentMimo,
  };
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
        if (!_closed && _pendingSource != null) await _switchSource();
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
      old.copyWith(
        queue: List.unmodifiable(items),
        index: play ? (existing < 0 ? items.length - 1 : existing) : old.index,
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
    _checkpoint(_state.checkpoint.copyWith(queue: const [], index: 0));
    _emit(SpeechPlaybackStatus.idle, passage: '');
    await media?.setActive(false);
    await _save();
  });

  Future<void> select(int index) => _command((token) async {
    if (index < 0 || index >= _state.checkpoint.queue.length) return;
    final old = _state.checkpoint;
    _checkpoint(old.copyWith(index: index));
    await _save();
    if (_valid(token)) _launch(token);
  });

  Future<void> setSource(SpeechSource value) {
    if (!hasSource(value)) {
      return _command(
        (_) async => throw StateError('Speech source unavailable'),
      );
    }
    _pendingSource = value;
    return _command((token) async {
      await _save();
      if (online && _valid(token)) unawaited(loadVoices());
    });
  }

  // 紧接着的播放命令可以取代前一条命令，但不能撤销用户刚刚切回离线的选择。
  Future<void> _switchSource() async {
    await media?.setActive(false);
    if (_closed) return;
    _source = _pendingSource!;
    _pendingSource = null;
    _state = SpeechPlayback(
      checkpoint: _state.checkpoint,
      passage: _state.passage,
    );
    _emit(
      _state.current == null
          ? SpeechPlaybackStatus.idle
          : SpeechPlaybackStatus.paused,
    );
  }

  Future<void>? _loadingVoices;
  int? _loadingEpoch;

  Future<void> loadVoices() async {
    final token = _epoch;
    // 与切源同时打开音色面板时，等旧播放器停止后再读取新列表。
    await _commands;
    await initialize();
    if (!_valid(token) || _state.voices.isNotEmpty) return;
    if (_loadingEpoch == token) return _loadingVoices;
    _loadingEpoch = token;
    try {
      await (_loadingVoices = _loadVoices(token));
    } finally {
      if (_loadingEpoch == token) {
        _loadingEpoch = null;
        _loadingVoices = null;
      }
    }
  }

  Future<void> _loadVoices(int token) async {
    try {
      final voices = await _activeEngine.initialize();
      if (!_valid(token)) return;
      if (voices.isEmpty) throw StateError('No speech voices available');
      _state = SpeechPlayback(
        checkpoint: _state.checkpoint,
        status: _state.status,
        passage: _state.passage,
        voices: List.unmodifiable(voices),
      );
      _emit(
        _state.status == SpeechPlaybackStatus.failed
            ? (_state.current == null
                  ? SpeechPlaybackStatus.idle
                  : SpeechPlaybackStatus.paused)
            : _state.status,
      );
    } catch (error) {
      if (_valid(token)) _emit(SpeechPlaybackStatus.failed, error: error);
    }
  }

  Future<void> configure({String? voiceId, double? rate}) =>
      _command((_) async {
        if (rate != null && (!rate.isFinite || rate < .1 || rate > 1)) {
          throw ArgumentError('Invalid speech rate');
        }
        if (online && voiceId != null) _onlineVoices[source] = voiceId;
        final old = _state.checkpoint;
        final recent = voiceId == null
            ? null
            : List<String>.unmodifiable({voiceId, ...recentVoices}.take(5));
        _checkpoint(
          old.copyWith(
            voiceId: online ? null : voiceId,
            rate: rate,
            recentSystem: source == SpeechSource.system ? recent : null,
            recentEdge: source == SpeechSource.edge ? recent : null,
            recentMimo: source == SpeechSource.mimo ? recent : null,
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
    _checkpoint(old.copyWith(queue: List.unmodifiable(items)));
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
    if (!_valid(token)) return;
    unawaited(
      _run(token).catchError((Object error) async {
        if (_valid(token)) {
          _emit(SpeechPlaybackStatus.failed, error: error);
          await media?.setActive(false);
        }
      }),
    );
  }

  Future<void> _activateMedia(int token) async {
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
  }

  // 试听与正文共用音频焦点和取消序号，但不移动队列，也不等待发声结束才接受下一条命令。
  int? _previewToken;
  Future<bool> preview(SpeechVoice voice) async {
    if (!_state.voices.contains(voice)) return false;
    Future<bool>? result;
    final command = _command((token) async {
      if (!_state.voices.contains(voice)) return;
      if (_state.running) _emit(SpeechPlaybackStatus.paused);
      await _activateMedia(token);
      if (_valid(token)) result = _playSample(token, voice);
    });
    _previewToken = _epoch;
    await command;
    return await result ?? false;
  }

  Future<bool> _playSample(int token, SpeechVoice voice) async {
    try {
      final played = await _activeEngine.speak(
        voice.sample,
        voice,
        _state.checkpoint.rate,
      );
      return _valid(token) && played;
    } catch (_) {
      return false;
    } finally {
      if (_valid(token)) {
        _previewToken = null;
        await media?.setActive(false);
      }
    }
  }

  Future<void> stopPreview() async {
    if (_previewToken != _epoch || _closed) return;
    _previewToken = null;
    await _command((_) async {
      if (_state.running) _emit(SpeechPlaybackStatus.paused);
      await media?.setActive(false);
    });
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
    await _activateMedia(token);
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
            if (!_valid(token)) return;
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
      _checkpoint(old.copyWith(index: old.index + 1));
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
