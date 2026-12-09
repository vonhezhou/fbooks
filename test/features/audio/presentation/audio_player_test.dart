import 'dart:ui' show SemanticsAction;

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/audio/audio_controller.dart';
import 'package:fbooks/application/audio/local_audio_importer.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/audio/audio_chapter.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/cupertino.dart';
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

class _Chapters implements AudioChapterReader {
  _Chapters({this.secondStart = const Duration(seconds: 12)});
  final Duration secondStart;
  bool fail = false;
  @override
  Future<List<AudioChapter>> read(Uri file) async {
    if (fail) throw const FormatException('Invalid chapter table');
    return [
      const AudioChapter(title: '开篇', start: Duration.zero),
      AudioChapter(
        title: 'Chapter two · 较长的多语言章节标题用于窄屏换行检查',
        start: secondStart,
      ),
    ];
  }
}

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('start-only audio disables all seek entry points at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tracks = MemoryAudioTracks()
        ..items['first'] = testAudioTrack(
          'first',
          position: const Duration(seconds: 9),
        );
      final engine = TestAudioEngine();
      final inspector = TestAudioInspector()..seekable = false;
      final controller = AudioController(
        engine: engine,
        tracks: tracks,
        selection: TestAudioSelection(),
        inspector: inspector,
        publications: speech.SpeechTestPublications(),
        media: TestAudioMedia(),
      );
      final container = ProviderContainer(
        overrides: [
          audioControllerProvider.overrideWithValue(controller),
          audioPlaybackProvider.overrideWith((ref) => controller.changes),
          audioTrackRepositoryProvider.overrideWithValue(tracks),
          audioPickerProvider.overrideWithValue(_Picker()),
          audioChapterReaderProvider.overrideWithValue(_Chapters()),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('zh'),
            theme: ThemeData(platform: TargetPlatform.android),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: AudioPlayerPanel(publicationId: 'book', title: 'Book'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final selecting = controller.select('first');
      await tester.pumpAndSettle();
      await selecting;
      expect(find.byKey(const Key('audio-start-only-hint')), findsOneWidget);
      final slider = find.byKey(const Key('audio-position'));
      expect(tester.widget<Slider>(slider).onChanged, isNull);
      expect(tester.widget<Slider>(slider).onChangeEnd, isNull);
      await tester.ensureVisible(slider);
      await tester.drag(slider, const Offset(80, 0));
      await tester.pumpAndSettle();
      final chapters = find.byKey(const Key('audio-chapters'));
      expect(tester.widget<OutlinedButton>(chapters).onPressed, isNull);
      expect(engine.seekPositions, isEmpty);
      expect(tracks.items['first']!.position, const Duration(seconds: 9));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      final closing = controller.close();
      await tester.runAsync(() async {});
      await tester.pump();
      await tester.runAsync(() async {});
      await tester.pump();
      await closing;
      await tester.runAsync(tracks.changes.close);
    });
  }

  testWidgets('iOS audio seek commits drag and semantics while paused', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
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
      final container = ProviderContainer(
        overrides: [
          audioControllerProvider.overrideWithValue(controller),
          audioPlaybackProvider.overrideWith((ref) => controller.changes),
          audioTrackRepositoryProvider.overrideWithValue(tracks),
          audioPickerProvider.overrideWithValue(_Picker()),
          audioChapterReaderProvider.overrideWithValue(_Chapters()),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: AudioPlayerPanel(publicationId: 'book', title: 'Book'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final selecting = controller.select('first');
      await tester.pumpAndSettle();
      await selecting;
      final pausing = controller.pause();
      await tester.pumpAndSettle();
      await pausing;
      final slider = find.byType(CupertinoSlider);
      expect(slider, findsOneWidget);
      // 从真实滑柄开始连续移动；抬起前只预览，不改托管音轨位置。
      final rect = tester.getRect(slider);
      final gesture = await tester.startGesture(
        Offset(rect.left + 14, rect.center.dy),
      );
      await gesture.moveBy(const Offset(25, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      expect(tracks.items['first']!.position, Duration.zero);
      await gesture.up();
      await tester.pumpAndSettle();
      final afterDrag = controller.state.position;
      expect(afterDrag, greaterThan(Duration.zero));
      expect(tracks.items['first']!.position, afterDrag);
      // 真正派发语义动作，不能调用控件回调冒充无障碍输入。
      final node = tester.getSemantics(slider);
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.increase),
        isTrue,
      );
      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
        node.id,
        SemanticsAction.increase,
      );
      await tester.pumpAndSettle();
      expect(controller.state.position, afterDrag + const Duration(seconds: 3));
      expect(tracks.items['first']!.position, controller.state.position);
      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
        tester.getSemantics(slider).id,
        SemanticsAction.decrease,
      );
      await tester.pumpAndSettle();
      expect(controller.state.position, afterDrag);
      expect(tracks.items['first']!.position, afterDrag);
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
    } finally {
      semantics.dispose();
    }
  });
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('audio controls, seek and picker retry fit width $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tracks = MemoryAudioTracks()
        ..items['first'] = testAudioTrack('first')
        ..items['second'] = testAudioTrack('second');
      final controller = AudioController(
        engine: TestAudioEngine(),
        tracks: tracks,
        selection: TestAudioSelection(),
        inspector: TestAudioInspector(),
        publications: speech.SpeechTestPublications(),
        media: TestAudioMedia(),
      );
      final picker = _Picker();
      final chapters = _Chapters(
        secondStart: const Duration(seconds: 12, microseconds: 750),
      )..fail = true;
      final container = ProviderContainer(
        overrides: [
          audioControllerProvider.overrideWithValue(controller),
          audioPlaybackProvider.overrideWith((ref) => controller.changes),
          audioTrackRepositoryProvider.overrideWithValue(tracks),
          audioPickerProvider.overrideWithValue(picker),
          audioChapterReaderProvider.overrideWithValue(chapters),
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
      // 损坏目录保留音频控制，重试后章节跳转沿用现有时钟且继续播放。
      expect(find.byKey(const Key('audio-chapters-retry')), findsOneWidget);
      chapters.fail = false;
      await tester.ensureVisible(find.byKey(const Key('audio-chapters-retry')));
      await tester.tap(find.byKey(const Key('audio-chapters-retry')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('audio-chapters')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('audio-chapter-1')));
      await tester.pumpAndSettle();
      expect(controller.state.position, const Duration(seconds: 12));
      expect(controller.state.status, AudioPlaybackStatus.playing);
      expect(tracks.items['first']!.position, const Duration(seconds: 12));
      // 暂停状态选择章节不隐式播放。
      final pauseForChapter = controller.pause();
      await tester.pumpAndSettle();
      await pauseForChapter;
      await tester.tap(find.byKey(const Key('audio-chapters')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('audio-chapter-0')));
      await tester.pumpAndSettle();
      expect(controller.state.position, Duration.zero);
      expect(controller.state.status, AudioPlaybackStatus.paused);
      expect(
        find.descendant(
          of: find.byKey(const Key('audio-chapters')),
          matching: find.text(
            '${AppLocalizations.of(tester.element(find.byKey(const Key('audio-chapters')))).tableOfContents} · 开篇',
          ),
        ),
        findsOneWidget,
      );
      // 暂停跳到带亚毫秒尾数的章节：按钮和重新打开后的选中行必须立即同步。
      await tester.tap(find.byKey(const Key('audio-chapters')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('audio-chapter-1')));
      await tester.pumpAndSettle();
      expect(controller.state.position, const Duration(seconds: 12));
      expect(controller.state.status, AudioPlaybackStatus.paused);
      expect(
        find.descendant(
          of: find.byKey(const Key('audio-chapters')),
          matching: find.text(
            '${AppLocalizations.of(tester.element(find.byKey(const Key('audio-chapters')))).tableOfContents} · Chapter two · 较长的多语言章节标题用于窄屏换行检查',
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('audio-chapters')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ListTile>(find.byKey(const ValueKey('audio-chapter-1')))
            .selected,
        isTrue,
      );
      await tester.tap(find.byKey(const ValueKey('audio-chapter-0')));
      await tester.pumpAndSettle();
      // 目录面板打开后切换音轨，旧面板结果不得跳转新音轨。
      await tester.tap(find.byKey(const Key('audio-chapters')));
      await tester.pumpAndSettle();
      final switching = controller.select('second');
      await tester.pumpAndSettle();
      await switching;
      await tester.tap(find.byKey(const ValueKey('audio-chapter-1')));
      await tester.pumpAndSettle();
      expect(controller.state.track!.id, 'second');
      expect(controller.state.position, Duration.zero);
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
