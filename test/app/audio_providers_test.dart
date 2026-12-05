import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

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
    'audio seeks refresh cached library progress outside the reader route',
    () async {
      final database = LocalDatabase.forTesting(NativeDatabase.memory());
      final container = ProviderContainer(
        overrides: [
          localDatabaseProvider.overrideWithValue(database),
          sharedPlaybackMediaProvider.overrideWith(
            (ref) => SystemSpeechMedia(nativeMedia: false),
          ),
          audioEngineProvider.overrideWith((ref) => TestAudioEngine()),
          audioFileInspectorProvider.overrideWith(
            (ref) => TestAudioInspector(),
          ),
          audioSelectionRepositoryProvider.overrideWith(
            (ref) => TestAudioSelection(),
          ),
        ],
      );
      final audio = container.read(audioControllerProvider);
      final media = container.read(sharedPlaybackMediaProvider);
      final progress = readingProgressProvider('book');
      try {
        await container
            .read(publicationRepositoryProvider)
            .save(
              const Publication(
                id: 'book',
                source: LibrarySource(
                  id: 'local',
                  kind: LibrarySourceKind.local,
                  name: 'Local',
                ),
                title: 'Audio book',
                format: PublicationFormat.audio,
              ),
            );
        final tracks = container.read(audioTrackRepositoryProvider);
        await tracks.add([testAudioTrack('first')]);
        await tracks.saveProgress(
          'first',
          revision: testAudioTrack('first').revision,
          position: const Duration(seconds: 6),
          duration: const Duration(seconds: 30),
          rate: 1,
        );
        await audio.preparePublication('book');
        expect((await container.read(progress.future))!.progression, .2);
        await audio.seek(const Duration(seconds: 15));
        final saved = (await container.read(progress.future))!;
        expect(saved.progression, .5);
        expect(
          (saved.locator as AudioLocator).position,
          const Duration(seconds: 15),
        );
        await audio.seek(const Duration(seconds: 3));
        expect((await container.read(progress.future))!.progression, .1);
        await audio.stop();
        expect((await container.read(progress.future))!.progression, .1);
      } finally {
        await audio.close();
        await media.close();
        container.dispose();
        await database.close();
      }
    },
  );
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
