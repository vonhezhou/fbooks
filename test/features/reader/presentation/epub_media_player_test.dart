import 'dart:async';
import 'dart:typed_data';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/features/reader/presentation/epub_media_player.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

class _Session extends Fake implements FlowReadingSession {}

class _Source extends Fake implements EpubOriginal, EpubChapterMedia {
  bool closed = false;
  @override
  Uri get location => Uri.parse('epub-local://book/chapter');
  @override
  Future<OriginalResource?> read(Uri url) async => null;
  @override
  List<EpubMediaItem> get media => const [
    (label: 'song', video: false, sourceCount: 1),
    (label: 'missing', video: true, sourceCount: 0),
    (label: 'film', video: true, sourceCount: 1),
  ];
  @override
  Future<OriginalResource?> readMedia(int index, {int candidate = 0}) async =>
      switch (index) {
        0 => (bytes: Uint8List(1), mimeType: 'audio/mpeg'),
        2 => (bytes: Uint8List(1), mimeType: 'video/mp4'),
        _ => null,
      };
  @override
  Future<void> close() async => closed = true;
}

class _Alternatives extends _Source {
  final candidates = <int>[];

  @override
  List<EpubMediaItem> get media => const [
    (label: 'alternate', video: false, sourceCount: 2),
  ];

  @override
  Future<OriginalResource?> readMedia(int index, {int candidate = 0}) async {
    candidates.add(candidate);
    return (
      bytes: Uint8List(1),
      mimeType: candidate == 0 ? 'audio/ogg' : 'audio/mp4',
    );
  }
}

class _Controller extends VideoPlayerController {
  _Controller({this.unsupported = false}) : super.asset('sample');
  final bool unsupported;
  final ready = Completer<void>();
  bool released = false;
  int plays = 0;
  Completer<void>? seekGate;
  @override
  Future<void> initialize() async {
    if (unsupported) throw const FormatException('codec');
    await ready.future;
    if (!released) {
      value = const VideoPlayerValue(
        duration: Duration(seconds: 60),
        isInitialized: true,
        size: Size(320, 180),
      );
    }
  }

  @override
  Future<void> play() async {
    plays++;
    value = value.copyWith(isPlaying: true);
  }

  @override
  Future<void> pause() async => value = value.copyWith(isPlaying: false);
  @override
  Future<void> setVolume(double volume) async {
    value = value.copyWith(volume: volume);
  }

  @override
  Future<void> seekTo(Duration position) async {
    await seekGate?.future;
    value = value.copyWith(position: position);
  }

  @override
  Future<void> dispose() async {
    released = true;
    await super.dispose();
  }
}

void main() {
  late _Controller controller;
  late _Source source;
  late EpubMediaDialog dialog;
  Future<void> open(WidgetTester tester, {int? index}) async {
    controller = _Controller();
    source = _Source();
    dialog = EpubMediaDialog();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prepareEpubMediaProvider.overrideWithValue((_) async => controller),
          openEpubOriginalProvider.overrideWithValue((_, _, _) async => source),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => dialog.show(
                  context,
                  _Session(),
                  0,
                  source: index == null ? null : source,
                  index: index,
                ),
                child: const Text('read'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('read'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('正文预载首帧与音频控件，不自动播放，切换互斥，离页关闭', (tester) async {
    final active = ValueNotifier<Object?>(null);
    final controllers = <_Controller>[];
    var opened = 0;
    final chapterSource = _Source();
    final session = _Session();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prepareEpubMediaProvider.overrideWithValue((_) async {
            final controller = _Controller()..ready.complete();
            controllers.add(controller);
            return controller;
          }),
          openEpubOriginalProvider.overrideWithValue((_, chapter, _) async {
            expect(chapter, 3);
            opened++;
            return chapterSource;
          }),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(
              children: [
                for (final index in [0, 1, 2])
                  InlineEpubMedia(
                    session: session,
                    media: (
                      chapter: 3,
                      index: index,
                      video: index == 2,
                      label: 'item $index',
                    ),
                    active: active,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(controllers, hasLength(2));
    expect(controllers.every((controller) => controller.plays == 0), isTrue);
    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(2));
    expect(find.byType(VideoPlayer), findsOneWidget);
    await tester.tap(find.byIcon(Icons.play_arrow).first);
    await tester.pumpAndSettle();
    expect(controllers.first.value.isPlaying, isTrue);
    await tester.tap(find.byTooltip('Mute').first);
    await tester.pumpAndSettle();
    expect(controllers.first.value.volume, 0);
    expect(controllers.last.value.volume, 1);
    await tester.tap(find.byTooltip('Unmute'));
    await tester.pumpAndSettle();
    expect(controllers.first.value.volume, 1);
    await tester.tap(find.byTooltip('item 2'));
    await tester.pumpAndSettle();
    expect(controllers.first.value.isPlaying, isFalse);
    expect(controllers.last.value.isPlaying, isTrue);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(Slider).hitTestable(), findsOneWidget);
    // 点按画面中央，由视频外层的手势区域唤回控件。
    await tester.tapAt(tester.getCenter(find.byType(VideoPlayer)));
    await tester.pumpAndSettle();
    expect(find.byType(Slider).hitTestable(), findsNWidgets(2));
    expect(controllers.last.value.isPlaying, isTrue);
    active.value = null;
    await tester.pumpAndSettle();
    expect(controllers.last.value.isPlaying, isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(controllers.every((controller) => controller.released), isTrue);
    expect(chapterSource.closed, isTrue);
  }, variant: const TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.windows,
    TargetPlatform.linux,
  }));

  testWidgets('滚入视口才加载，解码失败尝试下一来源，离屏释放', (tester) async {
    final scroll = ScrollController();
    final alternatives = _Alternatives();
    final controllers = <_Controller>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          openEpubOriginalProvider.overrideWithValue(
            (_, _, _) async => alternatives,
          ),
          prepareEpubMediaProvider.overrideWithValue((data) async {
            final controller = _Controller(
              unsupported: data.mimeType == 'audio/ogg',
            )..ready.complete();
            controllers.add(controller);
            return controller;
          }),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              height: 200,
              child: SingleChildScrollView(
                controller: scroll,
                child: FlowMediaViewport(
                  scroll: scroll,
                  bounds: () => const Rect.fromLTWH(0, 0, 800, 200),
                  child: Column(
                    children: [
                      const SizedBox(height: 300),
                      InlineEpubMedia(
                        session: _Session(),
                        media: (
                          chapter: 0,
                          index: 0,
                          video: false,
                          label: 'alternate',
                        ),
                        active: ValueNotifier<Object?>(null),
                      ),
                      const SizedBox(height: 300),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(alternatives.candidates, isEmpty);
    scroll.jumpTo(300);
    await tester.pumpAndSettle();
    expect(alternatives.candidates, [0, 1]);
    expect(controllers.first.released, isTrue);
    expect(controllers.last.plays, 0);
    expect(find.byType(Slider), findsOneWidget);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(controllers.last.released, isTrue);
    expect(alternatives.closed, isTrue);
  });

  testWidgets('Flutter 本章列表选择、暂停拖动与关闭释放', (tester) async {
    await open(tester);
    controller.ready.complete();
    await tester.tap(find.text('song'));
    await tester.pumpAndSettle();
    expect(controller.plays, 1);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pumpAndSettle();
    expect(controller.value.isPlaying, isFalse);
    await tester.drag(find.byType(Slider), const Offset(90, 0));
    await tester.pumpAndSettle();
    expect(controller.value.position, greaterThan(Duration.zero));
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(controller.released, isTrue);
    expect(source.closed, isTrue);
  });

  testWidgets('原版编号直接打开视频，暂停后可恢复，关闭保留原文章节', (tester) async {
    await open(tester, index: 2);
    controller.ready.complete();
    await tester.pumpAndSettle();
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(controller.plays, 1);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    expect(controller.plays, 2);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(controller.released, isTrue);
    expect(source.closed, isFalse);
  });

  testWidgets('暂停视频连续跳转，前一次完成时滑块仍显示最新目标', (tester) async {
    await open(tester, index: 2);
    controller.ready.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pumpAndSettle();

    final slider = find.byType(Slider);
    double shown() => tester.widget<Slider>(slider).value;
    final center = tester.getCenter(slider);
    final first = controller.seekGate = Completer<void>();
    await tester.tapAt(center + const Offset(40, 0));
    await tester.pumpAndSettle();
    final forward = shown();
    final second = controller.seekGate = Completer<void>();
    await tester.tapAt(center - const Offset(40, 0));
    await tester.pumpAndSettle();
    final back = shown();
    expect(back, lessThan(forward));
    first.complete();
    await tester.pumpAndSettle();
    expect(shown(), back);
    second.complete();
    await tester.pumpAndSettle();
    expect(shown(), back.roundToDouble());
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pumpAndSettle();
    controller.value = controller.value.copyWith(
      position: const Duration(seconds: 31),
    );
    await tester.pump();
    expect(shown(), 31000);
  });

  testWidgets('解码器在初始化前报告结束时释放资源，迟到的就绪事件不能启动播放', (tester) async {
    await open(tester, index: 2);
    controller.value = controller.value.copyWith(isCompleted: true);
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('cannot be played'), findsOneWidget);
    expect(controller.released, isTrue);
    controller.ready.complete();
    await tester.pumpAndSettle();
    expect(controller.plays, 0);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('read'), findsOneWidget);
  });

  testWidgets('解码器始终没有回执时退出加载，关闭后可继续阅读', (tester) async {
    await open(tester, index: 2);
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot be played'), findsOneWidget);
    expect(controller.released, isTrue);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('read'), findsOneWidget);
    expect(source.closed, isFalse);
  });

  testWidgets('原生解码失败时保留关闭入口并释放控制器', (tester) async {
    await open(tester, index: 2);
    controller.ready.completeError(const FormatException('codec'));
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot be played'), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(controller.released, isTrue);
    expect(controller.plays, 0);
  });

  testWidgets('原版换章时取消尚未完成的初始化，不关闭借用的章节', (tester) async {
    await open(tester, index: 0);
    dialog.close();
    await tester.pumpAndSettle();
    controller.ready.complete();
    await tester.pump();
    expect(controller.plays, 0);
    expect(controller.released, isTrue);
    expect(source.closed, isFalse);
  });

  testWidgets('原版资源缺失时关闭提示仍可阅读', (tester) async {
    await open(tester, index: 1);
    expect(find.textContaining('cannot be played'), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('read'), findsOneWidget);
    expect(controller.plays, 0);
  });
}
