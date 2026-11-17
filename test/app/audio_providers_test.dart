import '../support/media_overlay_fakes.dart';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/data/speech/system_speech_media.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../application/speech/speech_controller_test.dart' as speech;
import '../support/audio_fakes.dart';

void main() {
  test(
    'provider wiring transfers media ownership without dependency cycles',
    () async {
      final tracks = MemoryAudioTracks()
        ..items['first'] = testAudioTrack('first');
      final container = ProviderContainer(
        overrides: [
          sharedPlaybackMediaProvider.overrideWith(
            (ref) => SystemSpeechMedia(nativeMedia: false),
          ),
          audioTrackRepositoryProvider.overrideWithValue(tracks),
          mediaOverlayProgressRepositoryProvider.overrideWith(
            (ref) => MemoryOverlayProgress(),
          ),
          mediaOverlayEngineProvider.overrideWith((ref) => TestAudioEngine()),
          mediaOverlayCacheRootProvider.overrideWith(
            (ref) =>
                () async => Uri.directory('/tmp/overlay-cache'),
          ),
          audioEngineProvider.overrideWith((ref) => TestAudioEngine()),
          audioFileInspectorProvider.overrideWith(
            (ref) => TestAudioInspector(),
          ),
          audioSelectionRepositoryProvider.overrideWith(
            (ref) => TestAudioSelection(),
          ),
          speechEngineProvider.overrideWith((ref) => speech.SpeechTestEngine()),
          speechPlaybackRepositoryProvider.overrideWith(
            (ref) => speech.SpeechTestStore(),
          ),
          publicationRepositoryProvider.overrideWith(
            (ref) => TestOverlayPublications(),
          ),
          flowReadingSessionFactoryProvider.overrideWith(
            (ref) => TestOverlaySessions(),
          ),
        ],
      );
      final audio = container.read(audioControllerProvider);
      final tts = container.read(speechControllerProvider);
      final media = container.read(sharedPlaybackMediaProvider);
      final overlay = container.read(mediaOverlayControllerProvider);
      try {
        await audio.select('first');
        await tts.add(speech.book('book'), play: true);
        await speech.speechTick();
        expect(audio.state.status, AudioPlaybackStatus.paused);
        expect(tts.state.status, SpeechPlaybackStatus.playing);
        await audio.play();
        expect(tts.state.status, SpeechPlaybackStatus.paused);
        expect(audio.state.status, AudioPlaybackStatus.playing);
        await overlay.start('overlay-book');
        expect(audio.state.status, AudioPlaybackStatus.paused);
        expect(overlay.state.status, AudioPlaybackStatus.playing);
        await tts.play();
        await speech.speechTick();
        expect(overlay.state.status, AudioPlaybackStatus.paused);
        expect(tts.state.status, SpeechPlaybackStatus.playing);
      } finally {
        await overlay.close();
        await audio.close();
        await tts.close();
        await media.close();
        container.dispose();
        await tracks.changes.close();
      }
    },
  );
}
