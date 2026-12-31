import 'dart:async';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/application/speech/speech_passage.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:flutter_test/flutter_test.dart';

const chapters = [
  FlowChapter(
    index: 0,
    title: 'A',
    sourceKey: 'a',
    text: 'First sentence. Second sentence!',
  ),
  FlowChapter(index: 1, title: 'Empty', sourceKey: 'empty', text: ' \n'),
  FlowChapter(index: 2, title: 'B', sourceKey: 'b', text: 'Last sentence.'),
];
const beginning = TextOffsetLocator(chapterIndex: 0, offset: 0);
SpeechQueueItem book(String id, {TextOffsetLocator locator = beginning}) =>
    SpeechQueueItem(publicationId: id, title: id, locator: locator);

class SpeechTestEngine implements SpeechEngine {
  SpeechTestEngine({
    this.voice = const SpeechVoice(id: 'voice', name: 'Voice', locale: 'en-US'),
  });
  final SpeechVoice voice;
  final utterances = <String>[];
  final pending = <Completer<bool>>[];
  bool fail = false;
  Completer<void>? initializeGate;
  int initializations = 0;
  @override
  Future<List<SpeechVoice>> initialize() async {
    initializations++;
    await initializeGate?.future;
    if (fail) throw StateError('Speech unavailable');
    return [voice];
  }

  @override
  Future<bool> speak(String text, SpeechVoice voice, double rate) {
    utterances.add(text);
    final result = Completer<bool>();
    pending.add(result);
    return result.future;
  }

  @override
  Future<void> stop() async {
    for (final value in pending) {
      if (!value.isCompleted) value.complete(false);
    }
  }

  void finish() => pending.last.complete(true);
}

class SpeechTestStore implements SpeechPlaybackRepository {
  SpeechCheckpoint value = const SpeechCheckpoint();
  bool fail = false;
  @override
  Future<SpeechCheckpoint> load() async => value;
  @override
  Future<void> save(SpeechCheckpoint checkpoint) async {
    if (fail) throw StateError('Disk full');
    value = checkpoint;
  }
}

class SpeechTestPublications extends Fake implements PublicationRepository {
  bool missing = false;
  @override
  Future<Publication?> findById(String id) async => missing
      ? null
      : Publication(
          id: id,
          title: id,
          format: PublicationFormat.text,
          source: const LibrarySource(
            id: 'local',
            kind: LibrarySourceKind.local,
            name: 'Local',
          ),
        );
}

class SpeechTestSessions implements FlowReadingSessionFactory {
  List<FlowChapter> content = chapters;
  int opened = 0;
  int closed = 0;
  bool fail = false;
  Completer<void>? gate;
  @override
  Future<FlowReadingSession> open(Publication publication) async {
    opened++;
    return _Session(this, publication.id);
  }
}

class _SpeechMedia implements SpeechMedia {
  Future<void> Function()? interrupt;
  bool active = false;
  bool denyFocus = false;
  @override
  Future<void> initialize({
    required Future<void> Function() play,
    required Future<void> Function() pause,
    required Future<void> Function() stop,
    required Future<void> Function() next,
    required Future<void> Function() previous,
    required Future<void> Function(int) select,
  }) async {
    interrupt = pause;
  }

  @override
  void update(SpeechPlayback value) {}
  @override
  Future<void> setActive(bool value) async {
    if (value && denyFocus) throw StateError('Audio focus denied');
    active = value;
  }

  @override
  Future<void> close() async {
    active = false;
  }
}

class _Session implements FlowReadingSession {
  _Session(this.owner, this.id);
  final SpeechTestSessions owner;
  final String id;
  @override
  FlowDocument get document =>
      FlowDocument(publicationId: id, chapters: owner.content);
  @override
  Future<FlowChapter> loadChapter(int index) async {
    await owner.gate?.future;
    if (owner.fail) throw StateError('Missing chapter file');
    return owner.content[index];
  }

  @override
  Future<void> close() async {
    owner.closed++;
  }
}

Future<void> speechTick() async {
  for (var i = 0; i < 15; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late SpeechTestEngine engine;
  late SpeechTestStore store;
  late SpeechTestSessions sessions;
  late SpeechTestPublications publications;
  late SpeechController controller;
  setUp(() {
    engine = SpeechTestEngine();
    store = SpeechTestStore();
    sessions = SpeechTestSessions();
    publications = SpeechTestPublications();
    controller = SpeechController(
      engine: engine,
      repository: store,
      sessions: sessions,
      publications: publications,
    );
  });
  tearDown(() async {
    await controller.close();
    await speechTick();
  });

  test('试听可抢占、失败后恢复，退出不会停止已恢复的正文', () async {
    await controller.add(book('one'), play: true);
    await speechTick();
    final voice = controller.state.voices.single;
    final prior = store.value;
    final first = controller.preview(voice);
    await speechTick();
    expect(engine.utterances.last, voice.sample);
    expect(controller.state.status, SpeechPlaybackStatus.paused);
    final second = controller.preview(voice);
    await speechTick();
    expect(await first, isFalse);
    engine.pending.last.completeError(StateError('Unavailable'));
    expect(await second, isFalse);
    expect(store.value, same(prior));
    final third = controller.preview(voice);
    await speechTick();
    await controller.play();
    await controller.stopPreview();
    await speechTick();
    expect(await third, isFalse);
    expect(controller.state.status, SpeechPlaybackStatus.playing);
    expect(engine.utterances.last, 'First sentence.');
  });

  test('三种来源的音色各自去重，线上选择限本次会话，重启仍有最近记录', () async {
    final engines = {
      SpeechSource.edge: SpeechTestEngine(),
      SpeechSource.mimo: SpeechTestEngine(),
    };
    final c = SpeechController(
      engine: engine,
      onlineEngines: engines,
      repository: store,
      publications: publications,
      sessions: sessions,
    );
    for (final id in ['a', 'b', 'c', 'd', 'e', 'f', 'b']) {
      await c.configure(voiceId: id);
    }
    await c.setSource(SpeechSource.edge);
    expect(c.recentVoices, isEmpty);
    await c.configure(voiceId: 'online');
    await c.setSource(SpeechSource.mimo);
    expect(c.selectedVoice, isNull);
    expect(c.recentVoices, isEmpty);
    for (final id in ['m', 'n', 'o', 'p', 'q', 'r', 'n']) {
      await c.configure(voiceId: id);
    }
    await c.stop();
    expect(c.recentVoices, ['n', 'r', 'q', 'p', 'o']);
    await c.setSource(SpeechSource.edge);
    expect(c.selectedVoice, 'online');
    expect(c.recentVoices, ['online']);
    await c.setSource(SpeechSource.mimo);
    expect(c.selectedVoice, 'n');
    await c.close();
    final restored = SpeechController(
      engine: engine,
      onlineEngines: engines,
      repository: store,
      publications: publications,
      sessions: sessions,
    );
    addTearDown(restored.close);
    await restored.initialize();
    expect(restored.source, SpeechSource.system);
    expect(restored.selectedVoice, 'b');
    expect(restored.recentVoices, ['b', 'f', 'e', 'd', 'c']);
    await restored.setSource(SpeechSource.mimo);
    expect(restored.selectedVoice, isNull);
    expect(restored.recentVoices, ['n', 'r', 'q', 'p', 'o']);
  });

  test('线上断流保留当前句和系统语音，切换及重启均不自动发送', () async {
    final edge = SpeechTestEngine();
    final c = SpeechController(
      engine: engine,
      onlineEngines: {SpeechSource.edge: edge},
      repository: store,
      publications: publications,
      sessions: sessions,
    );
    await c.configure(voiceId: 'voice');
    await c.setSource(SpeechSource.edge);
    await speechTick();
    expect(edge.utterances, isEmpty);
    await c.add(
      book('one', locator: speechPassages(chapters.first)[1].locator),
      play: true,
    );
    await speechTick();
    expect(edge.utterances, ['Second sentence!']);
    edge.pending.single.completeError(StateError('Disconnected'));
    await speechTick();
    expect(c.state.status, SpeechPlaybackStatus.failed);
    expect(store.value.queue.single.locator.textRange!.start, 14);
    await c.configure(voiceId: 'edge-only');
    expect(store.value.voiceId, 'voice');
    await c.setSource(SpeechSource.system);
    expect(engine.utterances, isEmpty);
    await c.play();
    await speechTick();
    expect(engine.utterances, ['Second sentence!']);
    await c.setSource(SpeechSource.edge);
    await c.close();
    await controller.initialize();
    expect(controller.online, isFalse);
    expect(controller.state.status, SpeechPlaybackStatus.paused);
    expect(controller.selectedVoice, 'voice');
    expect(edge.utterances, hasLength(1));
  });

  test('语音列表仍在加载时允许切回离线并忽略迟到结果', () async {
    final edge = SpeechTestEngine()..initializeGate = Completer<void>();
    final c = SpeechController(
      engine: engine,
      onlineEngines: {SpeechSource.edge: edge},
      repository: store,
      publications: publications,
      sessions: sessions,
    );
    await c.setSource(SpeechSource.edge);
    await speechTick();
    expect(edge.initializations, 1);
    await c.setSource(SpeechSource.system);
    edge.initializeGate!.complete();
    await speechTick();
    expect(c.online, isFalse);
    expect(c.state.voices, isEmpty);
    await c.close();
  });

  test('切源同时打开音色面板只加载新来源，迟到的旧列表不能回写', () async {
    final edge = SpeechTestEngine()..initializeGate = Completer<void>();
    final mimo = SpeechTestEngine(
      voice: const SpeechVoice(id: 'mimo', name: 'MiMo', locale: 'zh-CN'),
    );
    final c = SpeechController(
      engine: engine,
      onlineEngines: {SpeechSource.edge: edge, SpeechSource.mimo: mimo},
      repository: store,
      publications: publications,
      sessions: sessions,
    );
    addTearDown(c.close);
    await c.setSource(SpeechSource.edge);
    await speechTick();
    expect(edge.initializations, 1);
    await Future.wait([c.setSource(SpeechSource.mimo), c.loadVoices()]);
    expect(c.state.voices.single.id, 'mimo');
    edge.initializeGate!.complete();
    await speechTick();
    expect(c.state.voices.single.id, 'mimo');
    expect(mimo.initializations, 1);
    expect(edge.initializations, 1);
    final preview = c.preview(c.state.voices.single);
    await speechTick();
    final offline = c.setSource(SpeechSource.system);
    mimo.finish();
    await offline;
    expect(await preview, isFalse);
    expect(c.state.voices, isEmpty);
  });

  test('线上切源使旧完成回执立即失效，暂停后手动从原句继续', () async {
    final edge = SpeechTestEngine();
    final mimo = SpeechTestEngine();
    final media = _SpeechMedia();
    final c = SpeechController(
      engine: engine,
      onlineEngines: {SpeechSource.edge: edge, SpeechSource.mimo: mimo},
      repository: store,
      publications: publications,
      sessions: sessions,
      media: media,
    );
    addTearDown(c.close);
    await c.setSource(SpeechSource.edge);
    await c.add(book('one'), play: true);
    await speechTick();
    final switchSource = c.setSource(SpeechSource.mimo);
    edge.finish();
    await switchSource;
    await speechTick();
    expect(c.state.status, SpeechPlaybackStatus.paused);
    expect(c.state.passage, 'First sentence.');
    expect(store.value.queue.single.locator.textRange!.start, 0);
    expect(media.active, isFalse);
    expect(mimo.utterances, isEmpty);
    await c.play();
    await speechTick();
    expect(mimo.utterances, ['First sentence.']);
    await Future.wait([c.setSource(SpeechSource.system), c.play()]);
    await speechTick();
    expect(c.source, SpeechSource.system);
    expect(mimo.pending.single.isCompleted, isTrue);
    expect(engine.utterances, ['First sentence.']);
    expect(edge.utterances, ['First sentence.']);
  });

  test('未配置的来源不能触发正文发送或丢失当前队列', () async {
    await controller.add(book('one'));
    expect(controller.hasSource(SpeechSource.mimo), isFalse);
    await controller.setSource(SpeechSource.mimo);
    expect(controller.state.status, SpeechPlaybackStatus.failed);
    expect(controller.state.current!.publicationId, 'one');
    expect(controller.source, SpeechSource.system);
    expect(engine.utterances, isEmpty);
  });

  test(
    'media interruption pauses durably and waits for explicit resume',
    () async {
      await controller.close();
      final media = _SpeechMedia();
      controller = SpeechController(
        engine: engine,
        repository: store,
        sessions: sessions,
        publications: publications,
        media: media,
      );
      await controller.add(book('one'), play: true);
      await speechTick();
      expect(media.active, isTrue);
      await media.interrupt!();
      await speechTick();
      expect(controller.state.status, SpeechPlaybackStatus.paused);
      expect(media.active, isFalse);
      expect(store.value.queue.single.locator.textRange!.start, 0);
      expect(engine.utterances, hasLength(1));
      await controller.play();
      await speechTick();
      expect(engine.utterances, hasLength(2));
      expect(media.active, isTrue);
    },
  );

  test('denied audio focus preserves queue without starting speech', () async {
    await controller.close();
    final media = _SpeechMedia()..denyFocus = true;
    controller = SpeechController(
      engine: engine,
      repository: store,
      sessions: sessions,
      publications: publications,
      media: media,
    );
    await controller.add(book('one'), play: true);
    await speechTick();
    expect(controller.state.status, SpeechPlaybackStatus.failed);
    expect(engine.utterances, isEmpty);
    expect(store.value.queue.single.publicationId, 'one');
    media.denyFocus = false;
    await controller.play();
    await speechTick();
    expect(controller.state.status, SpeechPlaybackStatus.playing);
  });

  test(
    'queue advances passages, empty chapters and books with durable ranges',
    () async {
      await controller.add(book('one'));
      await controller.add(book('two'));
      await controller.play();
      await speechTick();
      expect(engine.utterances, ['First sentence.']);
      expect(store.value.queue.first.locator.textRange!.start, 0);
      for (var i = 0; i < 6; i++) {
        engine.finish();
        await speechTick();
      }
      expect(engine.utterances, [
        'First sentence.',
        'Second sentence!',
        'Last sentence.',
        'First sentence.',
        'Second sentence!',
        'Last sentence.',
      ]);
      expect(controller.state.status, SpeechPlaybackStatus.completed);
      expect(store.value.index, 1);
      expect(sessions.closed, sessions.opened);
    },
  );

  test(
    'pause resumes the active passage and restart restores without speaking',
    () async {
      await controller.add(book('one'), play: true);
      await speechTick();
      engine.finish();
      await speechTick();
      await controller.pause();
      await speechTick();
      expect(controller.state.status, SpeechPlaybackStatus.paused);
      final restored = SpeechController(
        engine: SpeechTestEngine(),
        repository: store,
        publications: publications,
        sessions: sessions,
      );
      await restored.initialize();
      expect(restored.state.status, SpeechPlaybackStatus.paused);
      expect(restored.state.current!.locator.textRange!.start, 14);
      await restored.close();
      await controller.play();
      await speechTick();
      expect(engine.utterances.last, 'Second sentence!');
    },
  );

  test(
    'pause during initialization prevents speech and stale run cannot advance',
    () async {
      engine.initializeGate = Completer<void>();
      await controller.add(book('one'), play: true);
      await speechTick();
      await controller.pause();
      engine.initializeGate!.complete();
      await speechTick();
      expect(engine.utterances, isEmpty);
      expect(controller.state.status, SpeechPlaybackStatus.paused);
    },
  );

  test('pause during chapter load closes session without playing', () async {
    sessions.gate = Completer<void>();
    await controller.add(book('one'), play: true);
    await speechTick();
    await controller.pause();
    sessions.gate!.complete();
    await speechTick();
    expect(engine.utterances, isEmpty);
    expect(sessions.closed, 1);
  });

  test(
    'rapid switching and stop retain only latest transport intent',
    () async {
      await controller.add(book('one'), play: true);
      await speechTick();
      await controller.add(book('two'));
      await speechTick();
      await Future.wait([controller.select(1), controller.stop()]);
      await speechTick();
      expect(controller.state.current, isNull);
      expect(store.value.queue, isEmpty);
      expect(controller.state.status, SpeechPlaybackStatus.idle);
    },
  );

  test(
    'next and previous cross chapter boundaries and skip empty content',
    () async {
      await controller.add(book('one'), play: true);
      await speechTick();
      await controller.next();
      await speechTick();
      expect(engine.utterances.last, 'Second sentence!');
      await controller.next();
      await speechTick();
      expect(engine.utterances.last, 'Last sentence.');
      await controller.previous();
      await speechTick();
      expect(engine.utterances.last, 'Second sentence!');
    },
  );

  test(
    'changed content rejects saved revision and fresh start recovers',
    () async {
      final locator = speechPassages(chapters.first).first.locator;
      sessions.content = [
        const FlowChapter(
          index: 0,
          title: 'Changed',
          sourceKey: 'a',
          text: 'Replaced.',
        ),
      ];
      await controller.add(book('one', locator: locator), play: true);
      await speechTick();
      expect(controller.state.status, SpeechPlaybackStatus.failed);
      expect(engine.utterances, isEmpty);
      await controller.add(book('one'), play: true);
      await speechTick();
      expect(engine.utterances.single, 'Replaced.');
    },
  );

  test(
    'missing book and chapter errors preserve queue and allow retry',
    () async {
      publications.missing = true;
      await controller.add(book('one'), play: true);
      await speechTick();
      expect(controller.state.status, SpeechPlaybackStatus.failed);
      expect(store.value.queue.single.publicationId, 'one');
      publications.missing = false;
      sessions.fail = true;
      await controller.play();
      await speechTick();
      expect(controller.state.status, SpeechPlaybackStatus.failed);
      expect(sessions.closed, sessions.opened);
      sessions.fail = false;
      await controller.play();
      await speechTick();
      expect(controller.state.status, SpeechPlaybackStatus.playing);
    },
  );

  test(
    'checkpoint failure prevents speech then retry persists active range',
    () async {
      store.fail = true;
      await controller.add(book('one'), play: true);
      await speechTick();
      expect(controller.state.status, SpeechPlaybackStatus.failed);
      expect(engine.utterances, isEmpty);
      store.fail = false;
      await controller.play();
      await speechTick();
      expect(store.value.queue.single.locator.textRange, isNotNull);
      expect(engine.utterances.single, 'First sentence.');
    },
  );

  test('speech failure and removed voice preserve current locator', () async {
    engine.fail = true;
    await controller.add(book('one'), play: true);
    await speechTick();
    expect(controller.state.status, SpeechPlaybackStatus.failed);
    engine.fail = false;
    await controller.configure(voiceId: 'removed');
    await controller.play();
    await speechTick();
    expect(controller.state.status, SpeechPlaybackStatus.failed);
    expect(engine.utterances, isEmpty);
    await controller.configure(voiceId: 'voice', rate: .7);
    await controller.play();
    await speechTick();
    expect(controller.state.status, SpeechPlaybackStatus.playing);
    expect(store.value.rate, .7);
  });
}
