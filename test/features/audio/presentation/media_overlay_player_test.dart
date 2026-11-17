import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/audio/media_overlay_controller.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/features/audio/presentation/media_overlay_player.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/audio_fakes.dart';
import '../../../support/media_overlay_fakes.dart';

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('narration controls and follow setting work at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final progress = MemoryOverlayProgress();
      final controller = MediaOverlayController(
        engine: TestAudioEngine(),
        inspector: TestAudioInspector(),
        progress: progress,
        publications: TestOverlayPublications(),
        sessions: TestOverlaySessions(),
        media: TestAudioMedia(),
        cacheRoot: () async => Uri.directory('/tmp/overlay-cache'),
      );
      final container = ProviderContainer(
        overrides: [
          mediaOverlayControllerProvider.overrideWithValue(controller),
          mediaOverlayPlaybackProvider.overrideWith(
            (ref) => controller.changes,
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: width == 390 ? ThemeData.dark() : ThemeData.light(),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: MediaOverlayPlayer(
                publicationId: 'overlay-book',
                title: 'Narration',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('overlay-start')));
      await tester.pumpAndSettle();
      expect(controller.state.status, AudioPlaybackStatus.playing);
      expect(find.text('First passage'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(progress.value!.follow, false);
      await tester.tap(find.byTooltip('下一音轨'));
      await tester.pumpAndSettle();
      expect(find.text('Second passage'), findsOneWidget);
      final slider = tester.widget<Slider>(
        find.byKey(const Key('overlay-position')),
      );
      slider.onChangeEnd!(9000);
      await tester.pumpAndSettle();
      expect(controller.state.position, const Duration(seconds: 9));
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
    });
  }
}
