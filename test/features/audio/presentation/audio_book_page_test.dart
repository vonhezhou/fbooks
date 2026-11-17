import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/audio/audio_controller.dart';
import 'package:fbooks/application/audio/audio_publication_tracks.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/audio/presentation/audio_book_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../application/speech/speech_controller_test.dart' as speech;
import '../../../support/audio_fakes.dart';

class _Books extends speech.SpeechTestPublications {
  @override
  Future<Publication?> findById(String id) async => Publication(
    id: id,
    source: const LibrarySource(
      id: 'local',
      kind: LibrarySourceKind.local,
      name: 'Local',
    ),
    title: 'Audio book',
    format: PublicationFormat.audio,
    assets: [
      PublicationAsset(
        id: 'primary-file',
        publicationId: id,
        kind: PublicationAssetKind.managedFile,
        location: Uri.file('/tmp/book.mp3'),
      ),
    ],
  );
}

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'standalone audio opens paused and plays through the normal page at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final tracks = MemoryAudioTracks();
        final books = _Books();
        final engine = TestAudioEngine();
        final inspector = TestAudioInspector();
        final controller = AudioController(
          engine: engine,
          tracks: tracks,
          selection: TestAudioSelection(),
          inspector: inspector,
          publications: books,
          media: TestAudioMedia(),
        );
        final preparation = AudioPublicationTracks(
          publications: books,
          tracks: tracks,
          inspector: inspector,
        );
        final container = ProviderContainer(
          overrides: [
            audioControllerProvider.overrideWithValue(controller),
            audioPlaybackProvider.overrideWith((ref) => controller.changes),
            audioTrackRepositoryProvider.overrideWithValue(tracks),
            audioPublicationTracksProvider.overrideWithValue(preparation),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('zh'),
              theme: width == 390 ? ThemeData.dark() : ThemeData.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const AudioBookPage(
                publicationId: 'book',
                title: 'Audio book',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(controller.state.status, AudioPlaybackStatus.paused);
        expect(engine.state.playing, false);
        expect(controller.state.track!.isPrimary, true);
        await tester.tap(find.byTooltip('播放'));
        await tester.pumpAndSettle();
        expect(controller.state.status, AudioPlaybackStatus.playing);
        await tester.tap(find.byTooltip('暂停'));
        await tester.pumpAndSettle();
        expect(controller.state.status, AudioPlaybackStatus.paused);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        container.dispose();
        final closing = controller.close();
        await tester.runAsync(() async {});
        await tester.pump();
        await tester.runAsync(() async {});
        await tester.pump();
        await closing;
        await tester.runAsync(tracks.changes.close);
      },
    );
  }
}
