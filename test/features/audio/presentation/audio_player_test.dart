import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/audio/audio_controller.dart';
import 'package:fbooks/application/audio/local_audio_importer.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/audio_fakes.dart';
import '../../../application/speech/speech_controller_test.dart' as speech;

class _Picker implements LocalAudioPicker {
  bool fail = false;
  @override
  Future<List<AudioImportCandidate>> pick() async {
    if (fail) throw StateError('Picker failed');
    return [];
  }
}

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('audio controls, seek and picker retry fit width $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tracks = MemoryAudioTracks()
        ..items['first'] = testAudioTrack('first');
      final controller = AudioController(
        engine: TestAudioEngine(),
        tracks: tracks,
        selection: TestAudioSelection(),
        inspector: TestAudioInspector(),
        publications: speech.SpeechTestPublications(),
        media: TestAudioMedia(),
      );
      final picker = _Picker();
      final container = ProviderContainer(
        overrides: [
          audioControllerProvider.overrideWithValue(controller),
          audioPlaybackProvider.overrideWith((ref) => controller.changes),
          audioTrackRepositoryProvider.overrideWithValue(tracks),
          audioPickerProvider.overrideWithValue(picker),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData(
              brightness: width == 390 ? Brightness.dark : Brightness.light,
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: AudioPlayerPanel(publicationId: 'book', title: 'Book'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      picker.fail = true;
      await tester.tap(find.byKey(const Key('audio-import')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('audio-import-error')), findsOneWidget);
      picker.fail = false;
      await tester.tap(find.byKey(const Key('audio-import')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('audio-import-error')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('audio-track-first')));
      await tester.pumpAndSettle();
      expect(controller.state.status, AudioPlaybackStatus.playing);
      final slider = tester.widget<Slider>(
        find.byKey(const Key('audio-position')),
      );
      slider.onChangeEnd!(4000);
      await tester.pumpAndSettle();
      expect(controller.state.position, const Duration(seconds: 4));
      expect(find.text('0:00:04 / 0:00:30'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final paused = controller.pause();
      await tester.pumpAndSettle();
      await paused;
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      // 取消流时同时排空真实微任务和 Widget 测试时钟，确保资源完整关闭。
      final closing = controller.close();
      await tester.runAsync(() async {});
      await tester.pump();
      await tester.runAsync(() async {});
      await tester.pump();
      await closing;
      await tester.runAsync(tracks.changes.close);
    });
  }
}
