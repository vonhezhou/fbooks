import 'dart:async';
import 'dart:typed_data';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/features/reader/presentation/epub_media_player.dart';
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
    (label: 'song', video: false, available: true),
    (label: 'missing', video: true, available: false),
    (label: 'film', video: true, available: true),
  ];
  @override
  Future<OriginalResource?> readMedia(int index) async => switch (index) {
    0 => (bytes: Uint8List(1), mimeType: 'audio/mpeg'),
    2 => (bytes: Uint8List(1), mimeType: 'video/mp4'),
    _ => null,
  };
  @override
  Future<void> close() async => closed = true;
}

class _Controller extends VideoPlayerController {
  _Controller() : super.asset('sample');
  final ready = Completer<void>();
  bool released = false;
  int plays = 0;
  @override
  Future<void> initialize() async {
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
  Future<void> seekTo(Duration position) async =>
      value = value.copyWith(position: position);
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
