import 'package:fbooks/domain/audio/media_overlay.dart';

import 'dart:async';

import 'package:fbooks/application/audio/media_overlay_controller.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/audio_fakes.dart';
import '../../support/media_overlay_fakes.dart';
import '../speech/speech_controller_test.dart' show speechTick;

void main() {
  late TestAudioEngine engine;
  late MemoryOverlayProgress progress;
  late TestOverlaySessions sessions;
  late MediaOverlayController controller;
  MediaOverlayController create() => MediaOverlayController(
    engine: engine = TestAudioEngine(),
    inspector: TestAudioInspector(),
    progress: progress,
    publications: TestOverlayPublications(),
    sessions: sessions,
    media: TestAudioMedia(),
    cacheRoot: () async => Uri.directory('/tmp/overlay-cache'),
  );
  setUp(() {
    progress = MemoryOverlayProgress();
    sessions = TestOverlaySessions();
    controller = create();
  });
  tearDown(() => controller.close());
  test(
    'clip playback, independent saved clocks and paused process restoration',
    () async {
      await controller.start('overlay-book');
      expect(controller.state.status, AudioPlaybackStatus.playing);
      expect(engine.state.position, const Duration(seconds: 2));
      expect(engine.state.duration, const Duration(seconds: 6));
      engine.at(const Duration(seconds: 4));
      await controller.pause();
      expect(progress.value!.position, const Duration(seconds: 4));
      await controller.close();
      controller = create();
      await controller.initialize();
      expect(controller.state.status, AudioPlaybackStatus.paused);
      expect(controller.state.position, const Duration(seconds: 4));
      await controller.play();
      expect(engine.state.position, const Duration(seconds: 4));
    },
  );
  test(
    'switching books and closing the mini player retain each narration clock',
    () async {
      await controller.start('overlay-book');
      engine.at(const Duration(seconds: 4));
      await controller.pause();
      await controller.start('overlay-second');
      engine.at(const Duration(seconds: 5));
      await controller.pause();
      await controller.start('overlay-book');
      expect(controller.state.position, const Duration(seconds: 4));
      await controller.stop();
      expect(progress.value, isNull);
      await controller.start('overlay-second');
      expect(controller.state.position, const Duration(seconds: 5));
    },
  );
  test('native completion advances the ordered timeline and skips unvoiced audio gaps', () async {
    await controller.start('overlay-book');
    engine.at(const Duration(seconds: 6), completed: true);
    await speechTick();
    await speechTick();
    expect(controller.state.cueIndex, 1);
    expect(engine.state.position, const Duration(seconds: 8));
    engine.at(const Duration(seconds: 12), completed: true);
    await speechTick();
    expect(controller.state.status, AudioPlaybackStatus.completed);
    expect(progress.value!.position, const Duration(seconds: 12));
  });
  test(
    'seek, rate and manual selection preserve the intended playback state',
    () async {
      await controller.start('overlay-book');
      await controller.seek(const Duration(seconds: 5));
      expect(controller.state.status, AudioPlaybackStatus.playing);
      await controller.setRate(1.5);
      expect(controller.state.rate, 1.5);
      await controller.pause();
      await controller.seek(Duration.zero);
      expect(controller.state.position, const Duration(seconds: 2));
      expect(controller.state.status, AudioPlaybackStatus.paused);
      await controller.previousCue();
      expect(controller.state.status, AudioPlaybackStatus.paused);
      await controller.nextCue();
      expect(controller.state.cueIndex, 1);
      await controller.setFollow(false);
      expect(progress.value!.follow, false);
      await controller.stop();
      expect(progress.value, isNull);
      expect(controller.state.publicationId, isNull);
    },
  );
  test(
    'database failure retains the cue and resumes after storage recovers',
    () async {
      await controller.start('overlay-book');
      engine.at(const Duration(seconds: 4));
      progress.failSave = true;
      await controller.pause();
      expect(controller.state.status, AudioPlaybackStatus.failed);
      expect(engine.state.playing, false);
      progress.failSave = false;
      await controller.play();
      expect(controller.state.position, const Duration(seconds: 4));
      expect(controller.state.status, AudioPlaybackStatus.playing);
    },
  );
  test(
    'revised EPUB retains the old checkpoint until an explicit restart',
    () async {
      await controller.start('overlay-book');
      engine.at(const Duration(seconds: 4));
      await controller.pause();
      await controller.close();
      sessions.plan = overlayPlan(revision: List.filled(64, 'b').join());
      controller = create();
      await controller.play();
      expect(controller.state.status, AudioPlaybackStatus.failed);
      expect(progress.value!.revision, overlayRevision);
      await controller.start('overlay-book', fromStart: true);
      expect(controller.state.status, AudioPlaybackStatus.playing);
      expect(progress.value!.revision, sessions.plan!.revision);
      expect(controller.state.position, const Duration(seconds: 2));
    },
  );
  test('a replaced source during pause rejects stale timeline playback and permits repair', () async {
    await controller.start('overlay-book');
    engine.at(const Duration(seconds: 4));
    await controller.pause();
    sessions.opened!.current = false;
    sessions.plan = overlayPlan(revision: List.filled(64, 'b').join());
    await controller.play();
    expect(controller.state.status, AudioPlaybackStatus.failed);
    expect(progress.value!.revision, overlayRevision);
    expect(progress.value!.position, const Duration(seconds: 4));
    sessions.plan = overlayPlan();
    await controller.play();
    expect(controller.state.status, AudioPlaybackStatus.playing);
    expect(controller.state.position, const Duration(seconds: 4));
  });

  test(
    'millisecond persistence restores a fractional SMIL start boundary',
    () async {
      final cue = overlayPlan().cues.first;
      sessions.plan = MediaOverlayPlan(
        revision: overlayRevision,
        cues: [
          MediaOverlayCue(
            audioResource: cue.audioResource,
            begin: const Duration(microseconds: 2500),
            end: cue.end,
            locator: cue.locator,
            text: cue.text,
          ),
        ],
      );
      progress.value = MediaOverlayCheckpoint(
        publicationId: 'overlay-book',
        revision: overlayRevision,
        cueIndex: 0,
        position: const Duration(milliseconds: 2),
      );
      await controller.play();
      expect(controller.state.status, AudioPlaybackStatus.playing);
      expect(controller.state.position, const Duration(microseconds: 2500));
    },
  );
  test(
    'an out of range saved clock is preserved until explicit restart',
    () async {
      progress.value = MediaOverlayCheckpoint(
        publicationId: 'overlay-book',
        revision: overlayRevision,
        cueIndex: 0,
        position: const Duration(seconds: 99),
      );
      await controller.play();
      expect(controller.state.status, AudioPlaybackStatus.failed);
      expect(progress.value!.position, const Duration(seconds: 99));
      await controller.start('overlay-book', fromStart: true);
      expect(controller.state.position, const Duration(seconds: 2));
    },
  );
  test(
    'pause invalidates pending timeline loading and closes the stale session',
    () async {
      sessions.gate = Completer<void>();
      final start = controller.start('overlay-book');
      await speechTick();
      final paused = controller.pause();
      sessions.gate!.complete();
      await Future.wait([start, paused]);
      expect(controller.state.status, AudioPlaybackStatus.paused);
      expect(engine.state.playing, false);
      expect(sessions.opened!.closed, true);
    },
  );
  test('omitted clipEnd uses decoded resource duration even when a later cue starts earlier', () async {
    final original = overlayPlan();
    final cue = original.cues.first;
    sessions.plan = MediaOverlayPlan(
      revision: original.revision,
      cues: [
        MediaOverlayCue(
          audioResource: cue.audioResource,
          begin: cue.begin,
          locator: cue.locator,
          text: cue.text,
        ),
        original.cues.last,
      ],
    );
    await controller.start('overlay-book');
    expect(controller.state.end, const Duration(seconds: 30));
  });
  group('M4A decoder end boundary', () {
    void setLastCue(int endMs, {int beginMs = 8000}) {
      final plan = overlayPlan();
      final last = plan.cues.last;
      sessions.plan = MediaOverlayPlan(
        revision: plan.revision,
        cues: [
          plan.cues.first,
          MediaOverlayCue(
            audioResource: last.audioResource,
            begin: Duration(milliseconds: beginMs),
            end: Duration(milliseconds: endMs),
            locator: last.locator,
            text: last.text,
          ),
        ],
      );
    }

    test('automatic advance clips a 50 ms decoder shortfall', () async {
      setLastCue(30050);
      await controller.start('overlay-book');
      engine.at(const Duration(seconds: 6), completed: true);
      await speechTick();
      await speechTick();
      expect(controller.state.cueIndex, 1);
      expect(controller.state.status, AudioPlaybackStatus.playing);
      expect(engine.state.duration, const Duration(seconds: 30));
      expect(controller.state.end, const Duration(seconds: 30));
    });

    test('restores a checkpoint at the declared resource end', () async {
      setLastCue(30050);
      progress.value = MediaOverlayCheckpoint(
        publicationId: 'overlay-book',
        revision: overlayRevision,
        cueIndex: 1,
        position: const Duration(milliseconds: 30050),
      );
      await controller.play();
      expect(controller.state.status, AudioPlaybackStatus.playing);
      expect(engine.state.position, const Duration(seconds: 8));
    });

    test('rejects a larger overrun', () async {
      setLastCue(30051);
      await controller.start('overlay-book');
      await controller.nextCue();
      expect(controller.state.status, AudioPlaybackStatus.failed);
      expect(engine.state.playing, isFalse);
    });

    test('never clips a cue to an empty interval', () async {
      setLastCue(30050, beginMs: 30000);
      await controller.start('overlay-book');
      await controller.nextCue();
      expect(controller.state.status, AudioPlaybackStatus.failed);
      expect(engine.state.playing, isFalse);
    });
  });

  test(
    'audio intervals beyond the decoded resource are rejected before playback',
    () async {
      final original = overlayPlan().cues.first;
      sessions.plan = MediaOverlayPlan(
        revision: overlayRevision,
        cues: [
          MediaOverlayCue(
            audioResource: original.audioResource,
            begin: original.begin,
            end: const Duration(seconds: 50),
            locator: original.locator,
            text: original.text,
          ),
        ],
      );
      await controller.start('overlay-book');
      expect(controller.state.status, AudioPlaybackStatus.failed);
      expect(engine.state.playing, false);
    },
  );
  test('absent overlays fail and a repaired package can be retried', () async {
    sessions.plan = null;
    await controller.start('overlay-book');
    expect(controller.state.status, AudioPlaybackStatus.failed);
    expect(engine.state.playing, false);
    sessions.plan = overlayPlan();
    await controller.start('overlay-book', fromStart: true);
    expect(controller.state.status, AudioPlaybackStatus.playing);
  });
}
