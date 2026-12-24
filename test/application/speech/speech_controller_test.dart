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
  final utterances = <String>[];
  final pending = <Completer<bool>>[];
  bool fail = false;
  Completer<void>? initializeGate;
  @override
  Future<List<SpeechVoice>> initialize() async {
    await initializeGate?.future;
    if (fail) throw StateError('Speech unavailable');
    return const [SpeechVoice(id: 'voice', name: 'Voice', locale: 'en-US')];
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

  test('最近音色按引擎隔离、去重限五条，清空队列保留选择记录', () async {
    final c = SpeechController(
      engine: engine,
      onlineEngine: SpeechTestEngine(),
      repository: store,
      publications: publications,
      sessions: sessions,
    );
    for (final id in ['a', 'b', 'c', 'd', 'e', 'f', 'b']) {
      await c.configure(voiceId: id);
    }
    await c.setOnline(true);
    expect(c.recentVoices, isEmpty);
    await c.configure(voiceId: 'online');
    await c.stop();
    expect(c.recentVoices, ['online']);
    await c.close();
    await controller.initialize();
    expect(controller.online, isFalse);
    expect(controller.recentVoices, ['b', 'f', 'e', 'd', 'c']);
  });

  test('线上断流保留当前句和系统语音，切换及重启均不自动发送', () async {
    final edge = SpeechTestEngine();
    final c = SpeechController(
      engine: engine,
      onlineEngine: edge,
      repository: store,
      publications: publications,
      sessions: sessions,
    );
    await c.configure(voiceId: 'voice');
    await c.setOnline(true);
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
    await c.setOnline(false);
    expect(engine.utterances, isEmpty);
    await c.play();
    await speechTick();
    expect(engine.utterances, ['Second sentence!']);
    await c.setOnline(true);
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
      onlineEngine: edge,
      repository: store,
      publications: publications,
      sessions: sessions,
    );
    await c.setOnline(true);
    await c.setOnline(false);
    edge.initializeGate!.complete();
    await speechTick();
    expect(c.online, isFalse);
    expect(c.state.voices, isEmpty);
    await c.close();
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
