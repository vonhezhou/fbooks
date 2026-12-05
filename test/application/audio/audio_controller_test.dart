import 'dart:async';

import 'package:fbooks/application/audio/audio_controller.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/data/speech/system_speech_media.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/audio_fakes.dart';
import '../speech/speech_controller_test.dart' as speech;

void main() {
  late MemoryAudioTracks tracks;
  late TestAudioEngine engine;
  late TestAudioSelection selection;
  late TestAudioInspector inspector;
  late TestAudioMedia media;
  late AudioController controller;
  late List<Duration> savedPositions;
  setUp(() {
    savedPositions = [];
    tracks = MemoryAudioTracks()
      ..items['first'] = testAudioTrack('first')
      ..items['second'] = testAudioTrack('second');
    engine = TestAudioEngine();
    selection = TestAudioSelection();
    inspector = TestAudioInspector();
    media = TestAudioMedia();
    controller = AudioController(
      engine: engine,
      tracks: tracks,
      selection: selection,
      inspector: inspector,
      publications: speech.SpeechTestPublications(),
      media: media,
      onProgressSaved: (_) =>
          savedPositions.add(tracks.items['first']!.position),
    );
  });
  tearDown(() async {
    await controller.close();
    await tracks.changes.close();
  });

  test(
    'progress notifications follow successful saves and recover after failure',
    () async {
      await controller.preparePublication('book');
      await controller.seek(const Duration(seconds: 9));
      expect(savedPositions, [const Duration(seconds: 9)]);
      tracks.failSave = true;
      await controller.seek(const Duration(seconds: 15));
      expect(controller.state.status, AudioPlaybackStatus.failed);
      expect(savedPositions, [const Duration(seconds: 9)]);
      expect(tracks.items['first']!.position, const Duration(seconds: 9));
      tracks.failSave = false;
      await controller.seek(const Duration(seconds: 12));
      expect(savedPositions, [
        const Duration(seconds: 9),
        const Duration(seconds: 12),
      ]);
    },
  );

  test(
    'start-only audio preserves checkpoints and resumes its loaded session',
    () async {
      tracks.items['first'] = testAudioTrack(
        'first',
        position: const Duration(seconds: 9),
      );
      inspector.seekable = false;
      await controller.select('first');
      expect(controller.state.canSeek, isFalse);
      expect(engine.loadPositions, [Duration.zero]);
      expect(controller.state.position, Duration.zero);
      engine.at(const Duration(seconds: 5));
      await controller.pause();
      expect(tracks.items['first']!.position, const Duration(seconds: 9));
      await controller.play();
      expect(engine.loadPositions, [Duration.zero]);
      expect(controller.state.position, const Duration(seconds: 5));
      await controller.seek(const Duration(seconds: 20));
      expect(engine.seekPositions, isEmpty);
      expect(controller.state.position, const Duration(seconds: 5));
      expect(tracks.items['first']!.position, const Duration(seconds: 9));
      await controller.setRate(1.5);
      expect(engine.loadPositions, [Duration.zero]);
      engine.at(const Duration(seconds: 12));
      await controller.pause();
      expect(tracks.items['first']!.position, const Duration(seconds: 12));
      expect(tracks.items['first']!.rate, 1.5);
      await controller.select('first', fromStart: true);
      expect(engine.loadPositions, [Duration.zero, Duration.zero]);
      expect(tracks.items['first']!.position, const Duration(seconds: 12));
      await controller.stop();
      selection.value = 'first';
      final coldEngine = TestAudioEngine();
      final restored = AudioController(
        engine: coldEngine,
        tracks: tracks,
        selection: selection,
        inspector: inspector,
        publications: speech.SpeechTestPublications(),
        media: TestAudioMedia(),
      );
      await restored.initialize();
      expect(restored.state.position, const Duration(seconds: 12));
      expect(restored.state.canSeek, isFalse);
      await restored.play();
      expect(coldEngine.loadPositions, [Duration.zero]);
      await restored.close();
      expect(tracks.items['first']!.position, const Duration(seconds: 12));
    },
  );

  test(
    'start-only seek before loading cannot replace a restored checkpoint',
    () async {
      tracks.items['first'] = testAudioTrack(
        'first',
        position: const Duration(seconds: 9),
      );
      selection.value = 'first';
      inspector.seekable = false;
      await controller.seek(const Duration(seconds: 20));
      expect(engine.loadPositions, isEmpty);
      expect(engine.seekPositions, isEmpty);
      expect(tracks.items['first']!.position, const Duration(seconds: 9));
      inspector.seekable = true;
      await controller.select('second');
      expect(controller.state.canSeek, isTrue);
      await controller.seek(const Duration(seconds: 3));
      expect(tracks.items['second']!.position, const Duration(seconds: 3));
    },
  );

  test(
    'completed start-only audio reloads at zero without erasing completion',
    () async {
      tracks.items.remove('second');
      inspector.seekable = false;
      await controller.select('first');
      engine.at(const Duration(seconds: 30), completed: true);
      await speech.speechTick();
      await speech.speechTick();
      expect(controller.state.status, AudioPlaybackStatus.completed);
      await controller.play();
      expect(engine.loadPositions, [Duration.zero, Duration.zero]);
      expect(controller.state.position, Duration.zero);
      expect(tracks.items['first']!.position, const Duration(seconds: 30));
    },
  );

  test('pause stores the real clock and restoration remains paused until requested', () async {
    await controller.select('first');
    engine.at(const Duration(seconds: 9));
    await controller.pause();
    expect(tracks.items['first']!.position, const Duration(seconds: 9));
    final restored = AudioController(
      engine: TestAudioEngine(),
      tracks: tracks,
      selection: selection,
      inspector: inspector,
      publications: speech.SpeechTestPublications(),
      media: TestAudioMedia(),
    );
    await restored.initialize();
    expect(restored.state.status, AudioPlaybackStatus.paused);
    expect(restored.state.position, const Duration(seconds: 9));
    await restored.play();
    expect(restored.state.position, const Duration(seconds: 9));
    await restored.close();
  });

  test(
    'seeking and speed changes preserve active playback and clamp the clock',
    () async {
      await controller.select('first');
      await controller.seek(const Duration(seconds: 12));
      expect(controller.state.position, const Duration(seconds: 12));
      expect(controller.state.status, AudioPlaybackStatus.playing);
      await controller.setRate(1.5);
      expect(controller.state.rate, 1.5);
      expect(controller.state.position, const Duration(seconds: 12));
      await controller.pause();
      await controller.seek(const Duration(seconds: -10));
      expect(controller.state.position, Duration.zero);
      expect(controller.state.status, AudioPlaybackStatus.paused);
      await controller.play();
      await controller.seek(const Duration(seconds: 99));
      expect(controller.state.position, const Duration(seconds: 30));
      expect(controller.state.status, AudioPlaybackStatus.completed);
      expect(engine.state.playing, false);
    },
  );

  test(
    'changed or missing files preserve progress and allow replay after repair',
    () async {
      await controller.select('first');
      engine.at(const Duration(seconds: 7));
      await controller.pause();
      inspector.changed = true;
      await controller.play();
      expect(controller.state.status, AudioPlaybackStatus.failed);
      expect(tracks.items['first']!.position, const Duration(seconds: 7));
      inspector.changed = false;
      inspector.missing = true;
      await controller.play();
      expect(controller.state.status, AudioPlaybackStatus.failed);
      inspector.missing = false;
      await controller.play();
      expect(controller.state.position, const Duration(seconds: 7));
      expect(controller.state.status, AudioPlaybackStatus.playing);
    },
  );

  test(
    'failed progress writes pause playback and recover after storage returns',
    () async {
      await controller.select('first');
      engine.at(const Duration(seconds: 8));
      tracks.failSave = true;
      await controller.pause();
      expect(controller.state.status, AudioPlaybackStatus.failed);
      expect(engine.state.playing, false);
      tracks.failSave = false;
      await controller.pause();
      expect(tracks.items['first']!.position, const Duration(seconds: 8));
    },
  );

  test('deleting the paired track stops playback and still permits clearing the player', () async {
    await controller.select('first');
    await tracks.delete('book', 'first');
    await speech.speechTick();
    expect(controller.state.status, AudioPlaybackStatus.failed);
    expect(engine.state.playing, false);
    await controller.stop();
    expect(controller.state.track, isNull);
    expect(selection.value, isNull);
  });

  test('later pause cancels pending loading before playback starts', () async {
    engine.loadGate = Completer<void>();
    final play = controller.select('first');
    await speech.speechTick();
    final pause = controller.pause();
    engine.loadGate!.complete();
    await Future.wait([play, pause]);
    expect(engine.state.playing, false);
    expect(controller.state.status, AudioPlaybackStatus.paused);
  });

  test('a newer stored audio revision prevents stale clock writes and resumes its reset position', () async {
    await controller.select('first');
    engine.at(const Duration(seconds: 7));
    await controller.pause();
    final old = tracks.items['first']!;
    tracks.items['first'] = AudioTrack(
      id: old.id,
      publicationId: old.publicationId,
      title: old.title,
      location: old.location,
      revision: List.filled(64, 'c').join(),
      duration: old.duration,
    );
    inspector.changed = true;
    await controller.pause();
    expect(tracks.items['first']!.position, Duration.zero);
    await controller.play();
    expect(controller.state.status, AudioPlaybackStatus.playing);
    expect(controller.state.position, Duration.zero);
  });
  test(
    'completed audio advances tracks and retains each separate position',
    () async {
      await controller.select('first');
      engine.at(const Duration(seconds: 30), completed: true);
      await speech.speechTick();
      await speech.speechTick();
      expect(controller.state.track!.id, 'second');
      expect(tracks.items['first']!.position, const Duration(seconds: 30));
      expect(controller.state.position, Duration.zero);
    },
  );

  test(
    'real shared arbitration interrupts the previous engine in both directions',
    () async {
      await controller.close();
      late SpeechController tts;
      final shared = SystemSpeechMedia(
        nativeMedia: false,
        interruptSpeech: () => tts.interrupt(),
        interruptAudio: () => controller.interrupt(),
      );
      final voice = speech.SpeechTestEngine();
      tts = SpeechController(
        engine: voice,
        repository: speech.SpeechTestStore(),
        publications: speech.SpeechTestPublications(),
        sessions: speech.SpeechTestSessions(),
        media: shared,
      );
      controller = AudioController(
        engine: engine = TestAudioEngine(),
        tracks: tracks,
        selection: selection,
        inspector: inspector,
        publications: speech.SpeechTestPublications(),
        media: shared,
      );
      await tts.add(speech.book('book'), play: true);
      await speech.speechTick();
      expect(tts.state.status, SpeechPlaybackStatus.playing);
      await controller.select('first');
      expect(tts.state.status, SpeechPlaybackStatus.paused);
      expect(engine.state.playing, true);
      await tts.play();
      await speech.speechTick();
      expect(engine.state.playing, false);
      expect(controller.state.status, AudioPlaybackStatus.paused);
      expect(tts.state.status, SpeechPlaybackStatus.playing);
      await tts.close();
    },
  );
}
