import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/features/speech/presentation/speech_player.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/speech/speech_controller_test.dart' as support;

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
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(controller.follow, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
    });
  }
}
