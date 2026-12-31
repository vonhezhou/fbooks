import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/features/speech/presentation/voice_picker.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../application/speech/speech_controller_test.dart' as support;

class _Engine extends support.SpeechTestEngine {
  @override
  Future<List<SpeechVoice>> initialize() async => const [
    SpeechVoice(
      id: 'zh-CN-XiaoxiaoNeural',
      name: '晓晓',
      locale: 'zh-CN',
      gender: SpeechGender.female,
    ),
    SpeechVoice(
      id: 'yun',
      name: '云希',
      locale: 'zh_CN',
      gender: SpeechGender.male,
    ),
    SpeechVoice(
      id: 'hk',
      name: '曉佳',
      locale: 'zh-HK',
      gender: SpeechGender.female,
    ),
    SpeechVoice(
      id: 'en',
      name: 'A very long English voice name that must wrap on a phone',
      locale: 'en-US',
    ),
  ];
}

void main() {
  testWidgets('切换线上来源后，旧选择器不能试听或保存同名音色', (tester) async {
    final mimo = support.SpeechTestEngine();
    final controller = SpeechController(
      engine: support.SpeechTestEngine(),
      onlineEngines: {
        SpeechSource.edge: support.SpeechTestEngine(),
        SpeechSource.mimo: mimo,
      },
      repository: support.SpeechTestStore(),
      publications: support.SpeechTestPublications(),
      sessions: support.SpeechTestSessions(),
    );
    await controller.setSource(SpeechSource.edge);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: VoicePickerTile(controller: controller)),
      ),
    );
    await tester.tap(find.byKey(const Key('speech-voice')));
    await tester.pumpAndSettle();
    await controller.setSource(SpeechSource.mimo);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_circle_outline));
    await tester.pumpAndSettle();
    expect(mimo.utterances, isEmpty);
    await tester.tap(find.text('Voice'));
    await tester.pumpAndSettle();
    expect(controller.selectedVoice, isNull);
    expect(controller.recentVoices, isEmpty);
    await controller.close();
  });

  testWidgets('离线音色加载失败可以重试，无性别信息时隐藏筛选', (tester) async {
    final engine = support.SpeechTestEngine()..fail = true;
    final controller = SpeechController(
      engine: engine,
      repository: support.SpeechTestStore(),
      publications: support.SpeechTestPublications(),
      sessions: support.SpeechTestSessions(),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: VoicePickerTile(controller: controller)),
      ),
    );
    await tester.tap(find.byKey(const Key('speech-voice')));
    await tester.pumpAndSettle();
    engine.fail = false;
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('Voice'), findsOneWidget);
    await tester.tap(find.text('Voice'));
    await tester.pumpAndSettle();
    expect(controller.selectedVoice, 'voice');
    await controller.close();
  });

  for (final width in [320.0, 800.0, 1280.0]) {
    testWidgets('试听、最近使用、地区与性别组合筛选 $width', (tester) async {
      tester.view.physicalSize = Size(width, width < 600 ? 640 : 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final engine = _Engine();
      final controller = SpeechController(
        engine: engine,
        repository: support.SpeechTestStore(),
        publications: support.SpeechTestPublications(),
        sessions: support.SpeechTestSessions(),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: VoicePickerTile(controller: controller)),
        ),
      );
      Future<void> tap(Finder target) async {
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      final open = find.byKey(const Key('speech-voice'));
      await tap(open);
      expect(find.text('曉佳'), findsOneWidget);
      await tap(find.byTooltip('试听 · 晓晓'));
      expect(controller.selectedVoice, isNull);
      expect(controller.recentVoices, isEmpty);
      await tap(find.text('女声').first);
      expect(engine.pending.single.isCompleted, isTrue);
      expect(find.text('云希'), findsNothing);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.enterText(find.byType(TextField), 'xiaoxiao');
      await tester.pumpAndSettle();
      expect(find.text('曉佳'), findsNothing);
      await tap(find.text('晓晓'));
      tester.view.resetViewInsets();
      expect(controller.selectedVoice, 'zh-CN-XiaoxiaoNeural');
      await tap(open);
      expect(find.text('最近使用'), findsOneWidget);
      expect(find.text('晓晓'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'en_US');
      await tester.pumpAndSettle();
      expect(find.textContaining('A very long'), findsOneWidget);
      await tap(find.byType(ActionChip));
      await tester.enterText(find.byType(TextField), '粤语');
      await tester.pumpAndSettle();
      await tap(find.text('粤语（中国香港）'));
      expect(find.text('晓晓'), findsNothing);
      await tap(find.text('男声').first);
      expect(find.text('没有匹配的音色'), findsOneWidget);
      await tap(find.text('清除筛选'));
      await tester.enterText(find.byType(TextField), 'en-us');
      await tester.pumpAndSettle();
      expect(find.textContaining('A very long'), findsOneWidget);
      await tap(find.byIcon(Icons.play_circle_outline));
      await tap(find.byIcon(Icons.close).last);
      expect(engine.pending.last.isCompleted, isTrue);
      expect(controller.recentVoices, ['zh-CN-XiaoxiaoNeural']);
      await controller.close();
    });
  }
}
