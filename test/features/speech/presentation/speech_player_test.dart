import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/features/audio/presentation/playback_chrome.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/features/speech/presentation/speech_player.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/speech/speech_controller_test.dart' as support;
import '../../../support/reader_settings_expectations.dart';

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('player controls, persistent queue and theme at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final engine = support.SpeechTestEngine();
      final controller = SpeechController(
        engine: engine,
        onlineEngines: {
          SpeechSource.edge: support.SpeechTestEngine(),
          SpeechSource.mimo: support.SpeechTestEngine(),
        },
        repository: support.SpeechTestStore(),
        publications: support.SpeechTestPublications(),
        sessions: support.SpeechTestSessions(),
      );
      await controller.initialize();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [speechControllerProvider.overrideWithValue(controller)],
          child: MaterialApp(
            theme: ThemeData.dark(),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: SpeechPlayer(start: support.book('one'))),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final edge = find.byKey(const Key('speech-edge'));
      await tester.tap(edge);
      await tester.pumpAndSettle();
      expect(find.textContaining('Microsoft'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(controller.online, isFalse);
      await tester.tap(edge);
      await tester.pumpAndSettle();
      await tester.tap(find.text('本次启用'));
      await tester.pumpAndSettle();
      expect(controller.source, SpeechSource.edge);
      expect(find.byType(Slider), findsOneWidget);
      await tester.tap(find.byKey(const Key('speech-system')));
      await tester.pumpAndSettle();
      expect(controller.online, isFalse);
      await tester.tap(find.text('从当前位置朗读'));
      await tester.pumpAndSettle();
      expect(controller.state.status, SpeechPlaybackStatus.playing);
      expect(find.byKey(const Key('speech-passage')), findsOneWidget);
      await tester.tap(find.byTooltip('暂停朗读'));
      await tester.pumpAndSettle();
      expect(controller.state.status, SpeechPlaybackStatus.paused);
      await tester.tap(find.byTooltip('继续朗读'));
      await tester.pumpAndSettle();
      expect(controller.state.status, SpeechPlaybackStatus.playing);
      await tester.tap(find.text('跟随朗读段落'));
      await tester.pumpAndSettle();
      expect(controller.follow, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
    });
  }
  testWidgets(
    'reader toolbar pauses and resumes without showing a playback bar',
    (tester) async {
      tester.view.physicalSize = const Size(390, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = SpeechController(
        engine: support.SpeechTestEngine(),
        repository: support.SpeechTestStore()
          ..value = SpeechCheckpoint(queue: [support.book('one')]),
        publications: support.SpeechTestPublications(),
        sessions: support.SpeechTestSessions(),
      );
      await controller.initialize();
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            speechControllerProvider.overrideWithValue(controller),
            audioPlaybackProvider.overrideWith(
              (ref) => Stream.value(const AudioPlayback()),
            ),
            mediaOverlayPlaybackProvider.overrideWith(
              (ref) => Stream.value(const MediaOverlayPlayback()),
            ),
          ],
          child: MaterialApp(
            navigatorKey: navigator,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => Overlay.wrap(
              child: SpeechPlaybackHost(
                onOpen: () => showSpeechPlayer(navigator.currentContext!),
                child: child!,
              ),
            ),
            home: const ReaderPlaybackRegion(
              active: true,
              controlsVisible: true,
              child: Scaffold(
                body: ReaderToolbar(title: 'one', publicationId: 'one'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final toggle = find.byKey(const Key('reader-playback-toggle'));
      expect(find.byKey(const Key('playback-controls')), findsNothing);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(controller.state.status, SpeechPlaybackStatus.playing);
      expect(find.byKey(const Key('playback-controls')), findsNothing);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(controller.state.status, SpeechPlaybackStatus.paused);
      await tapReaderAction(tester, 'Expand player');
      await tester.pumpAndSettle();
      expect(find.byType(SpeechPlayer), findsOneWidget);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('playback-controls')), findsNothing);
      expect(controller.state.status, SpeechPlaybackStatus.paused);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
    },
  );
}
