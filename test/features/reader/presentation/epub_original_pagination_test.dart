import 'dart:async';
import 'dart:convert';

import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/flow_original_offsets.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/reader/kf8_preview.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/epub_original_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> checkTransition(WidgetTester tester, EpubOriginal source) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final navigator = GlobalKey<NavigatorState>();
    final created = <AnimationStatus>[];
    late final MaterialPageRoute<void> route;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async {
      if (call.method == 'create') created.add(route.animation!.status);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform_views, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const SizedBox(),
      ),
    );
    route = MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => EpubOriginalPage(
        initialChapter: 0,
        session: _Session(),
        open: (_, _, _) async => source,
      ),
    );
    navigator.currentState!.push(route);
    await tester.pump();
    await tester.pump(route.transitionDuration ~/ 2);
    expect(route.animation!.status, AnimationStatus.forward);
    expect(created, isEmpty);
    await tester.pump(route.transitionDuration);
    await tester.pump();
    await tester.pump();
    expect(created, [AnimationStatus.completed]);
    await tester.pumpWidget(const SizedBox());
  }

  for (final format in ['EPUB', 'KF8']) {
    testWidgets(
      'Apple 平台的 $format 原版等全屏转场结束后才创建 WebView',
      (tester) => checkTransition(tester, format == 'EPUB' ? _Original() : _Preview()),
      variant: const TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      }),
    );
  }

  testWidgets('桌面 KF8 在原文映射完成后开放高亮，首次点击排除段首缩进', (tester) async {
    const chapter = FlowChapter(
      index: 0,
      title: '章',
      text: '  There was nothing',
      sourceKey: 'mobi:a.html',
      blocks: [FlowBlock.text([FlowInline(text: '  There was nothing')])],
    );
    const factory = MethodChannel('fbooks/epub-desktop');
    const script = 'assets/reader/epub_position.js';
    final messenger = tester.binding.defaultBinaryMessenger;
    final viewport = Completer<String>();
    String? request;
    // 只模拟桌面脚本资源与宿主，坐标和引文仍由实际阅读页计算。
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      if (const StringCodec().decodeMessage(message) != script) return null;
      return ByteData.sublistView(utf8.encode('locate'));
    });
    addTearDown(() {
      messenger.setMockMessageHandler('flutter/assets', null);
      rootBundle.evict(script);
    });
    final annotations = <(String, int?, int?)>[];
    late MethodChannel channel;
    messenger.setMockMethodCallHandler(factory, (call) async {
      channel = MethodChannel('fbooks/epub-original/${call.arguments}');
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'open') return true;
        if (call.method != 'evaluate') return null;
        if (call.arguments == 'locate(-2)') {
          return jsonEncode([chapter.text, 0, 13]);
        }
        request = call.arguments as String;
        return viewport.future;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(factory, null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: EpubOriginalPage(
          initialChapter: 0,
          session: _Session(chapter),
          open: (_, _, _) async => _Preview(chapter),
          onAnnotate: (locator, quote, _) async {
            final range = (locator as TextOffsetLocator).textRange;
            annotations.add((quote, range?.start, range?.end));
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    // 网页已加载，首次视口回执仍在途中。
    final ready = messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('ready')),
      (_) {},
    );
    await tester.pump();
    expect(request, 'locate(-1)');
    final highlight = find.byIcon(Icons.highlight);
    expect(highlight, findsNothing);
    viewport.complete(jsonEncode([chapter.text, 2, 0, 0, 1280, 608]));
    await tester.pumpAndSettle();
    await ready;
    await tester.tap(highlight);
    await tester.pumpAndSettle();
    expect(annotations, [('There was n', 0, 9)]);
    await tester.pumpWidget(const SizedBox());
  }, variant: const TargetPlatformVariant({
    TargetPlatform.linux,
    TargetPlatform.windows,
  }));

  testWidgets('KF8 同章批注跳转拒绝漂移的首字，视口稳定后可再次跳转', (tester) async {
    const chapter = FlowChapter(
      index: 0,
      title: '章',
      text: '正文',
      sourceKey: 'mobi:a.html',
      blocks: [FlowBlock.text([FlowInline(text: '正文')])],
    );
    final index = FlowTextIndex(chapter);
    final target = TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
      textRange: index.range(1, 2),
    );
    final messenger = tester.binding.defaultBinaryMessenger;
    final requests = <int>[];
    final preview = _Preview(chapter);
    final session = _Session(chapter);
    var stable = false;
    late MethodChannel channel;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async {
      if (call.method != 'create') return null;
      channel = MethodChannel("fbooks/epub-original/${call.arguments['id']}");
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'open') return true;
        if (call.method != 'position') return null;
        requests.add(call.arguments as int);
        final first = call.arguments == 1 || stable ? 1 : 0;
        return ['正文', first, 0, 0, 375, 630];
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform_views, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: EpubOriginalPage(
          initialChapter: 0,
          session: session,
          open: (_, _, _) async => preview,
          onAnnotations: (select) async => select(target),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('ready')),
      (_) {},
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(EpubOriginalPage));
    final error = find.text(
      AppLocalizations.of(context).selectionPositionUnavailable,
    );
    expect(requests, [-1]);
    for (final success in [false, true]) {
      stable = success;
      requests.clear();
      await tester.tap(find.byIcon(Icons.edit_note));
      await tester.pumpAndSettle();
      expect(requests, [1, -1], reason: 'stable=$success');
      expect(error, success ? findsNothing : findsOneWidget);
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('原版固定页按视口适配，复位和转屏沿用适宽，缺失尺寸时保留原生显示', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final commands = <List<int>>[];
    final other = <String>[];
    late MethodChannel channel;
    var valid = true;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method != 'create') return null;
      final view = channel = MethodChannel(
        "fbooks/epub-original/${call.arguments['id']}",
      );
      messenger.setMockMethodCallHandler(view, (call) async {
        if (call.method == 'open') {
          expect(call.arguments['fixed'], isTrue);
          expect(call.arguments['measure'], isFalse);
          return true;
        }
        if (call.method == 'fixedZoom') {
          final args = List<int>.from(call.arguments as List);
          if (args.isEmpty) return valid ? '[800,1000]' : [800.0, 0.0];
          commands.add(args);
          return [1.0];
        }
        if (call.method != 'close') other.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(view, null));
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        SystemChannels.platform_views,
        null,
      ),
    );
    Future<void> ready() async {
      await tester.pump();
      await tester.pump();
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('ready')),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: EpubOriginalPage(
          initialChapter: 0,
          session: _Session(),
          open: (_, _, _) async => _FixedOriginal(),
        ),
      ),
    );
    await ready();
    final strings = AppLocalizations.of(
      tester.element(find.byType(EpubOriginalPage)),
    );
    final menu = find.byKey(const Key('epub-original-tools'));
    final web = find.byType(UiKitView);
    final view = tester.getSize(web);
    expect(commands.single.first, (view.height * 1000).round());
    Future<void> choose(String label) async {
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.text(strings.textSize), findsNothing);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await choose(strings.pdfFitWidth);
    expect(commands.last.first, (view.width * 1250).round());
    await choose(strings.resetZoom);
    expect(commands.last, commands[1]);
    await tester.binding.setSurfaceSize(const Size(940, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpAndSettle();
    expect(commands.last.first, (tester.getSize(web).width * 1250).round());
    expect(commands.last.last, tester.getSize(web).height.round());
    valid = false;
    await tester.tap(find.byTooltip(strings.nextChapter));
    await ready();
    expect(menu, findsNothing);
    expect(web, findsOneWidget);
    expect(other, isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('原版翻页失败不跳章，分窗章退回滚动，跨章回翻重试后仍定位末页', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final commands = <int>[];
    final opened = <int>[];
    final measured = <bool>[];
    late MethodChannel channel;
    Object? turn;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method != 'create') return null;
      final id = call.arguments['id'];
      final view = channel = MethodChannel('fbooks/epub-original/$id');
      messenger.setMockMethodCallHandler(view, (call) async {
        if (call.method == 'open') {
          measured.add(call.arguments['measure'] as bool);
          return true;
        }
        if (call.method == 'position') {
          final start = call.arguments == 1 ? 1 : 0;
          return ['正文', start, 0, start * 100, 375, 630];
        }
        if (call.method == 'pagination') {
          final code = call.arguments as int;
          commands.add(code);
          if (code == 2 || code == -1) return turn;
          return [code == 0 ? 0 : 1];
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(view, null));
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        SystemChannels.platform_views,
        null,
      ),
    );

    Future<void> ready() async {
      await tester.pump();
      await tester.pump();
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('ready')),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const SizedBox(),
      ),
    );
    final session = _Session();
    final entry = FlowTextIndex(session.document.chapters.first);
    final route = MaterialPageRoute<TextOffsetLocator>(
      builder: (_) => EpubOriginalPage(
        initialChapter: 0,
        initialPosition: TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          textRange: entry.range(1, 1),
        ),
        session: session,
        open: (_, index, _) async {
          final fail = index == 0 && opened.lastOrNull == 1;
          opened.add(index);
          if (fail) throw StateError('上一章首次重开失败');
          return _Original();
        },
      ),
    );
    final result = navigator.currentState!.push(route);
    await tester.pump();
    await tester.pump(route.transitionDuration ~/ 2);
    await tester.pump(route.transitionDuration);
    expect(route.animation!.status, AnimationStatus.completed);
    await ready();
    final strings = AppLocalizations.of(
      tester.element(find.byType(EpubOriginalPage)),
    );
    Future<void> mode(String text) async {
      await tester.tap(find.byKey(const Key('epub-original-tools')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    expect(commands, isEmpty);
    await mode(strings.textPagedMode);
    await tester.tap(find.byTooltip(strings.nextPage));
    await tester.pumpAndSettle();
    expect(opened, [0]);
    expect(find.text(strings.unavailable), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    turn = [1.0];
    await tester.drag(find.byType(UiKitView), const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(commands, [1, 2, 2]);
    expect(opened, [0]);
    turn = '[0]';
    await tester.tap(find.byTooltip(strings.nextPage));
    await ready();
    expect(opened, [0, 1]);

    // 窗口目录的局部正文不能与原版整章互换定位。
    await tester.tap(find.byTooltip(strings.nextPage));
    await ready();
    expect(measured, [true, true, false]);
    expect(find.byTooltip(strings.nextPage), findsNothing);
    expect(commands.last, 2);
    await tester.tap(find.byTooltip(strings.previousChapter));
    await ready();
    expect(find.byTooltip(strings.previousPage), findsOneWidget);
    await tester.tap(find.byTooltip(strings.previousPage));
    await tester.pumpAndSettle();
    expect(opened, [0, 1, 2, 1, 0]);
    expect(commands.last, -1);
    await tester.tap(find.text(strings.retry));
    await ready();
    expect(opened, [0, 1, 2, 1, 0, 0]);
    expect(commands, [1, 2, 2, 2, 1, 2, 1, -1, 1, -2]);
    await mode(strings.textScrollMode);
    expect(commands.last, 0);
    expect(find.byTooltip(strings.nextPage), findsNothing);

    // 翻回入口章时已显式换页，即使落点之后没有再滚动也应接续。
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    final resumed = await result;
    expect(resumed?.chapterId, entry.chapterKey);
    expect(resumed?.textRange?.start, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

class _Session implements FlowReadingSession, FlowChapterWindowReader {
  _Session([this.firstChapter]);

  final FlowChapter? firstChapter;

  @override
  FlowChapterWindowIndex? chapterWindows(int chapter) => chapter == 2
      ? FlowChapterWindowIndex(
          chapterIndex: chapter,
          chapterKey: 'epub:2.xhtml#',
          revision: 'test',
          ends: [150000, 300000],
        )
      : null;

  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) =>
      throw StateError('原版不应读取局部窗口');

  @override
  late final document = FlowDocument(
    publicationId: 'book',
    chapters: [
      ?firstChapter,
      for (var i = firstChapter == null ? 0 : 1; i < 3; i++)
        FlowChapter(
          index: i,
          title: '章$i',
          text: i == 2 ? '' : '正文',
          sourceKey: 'epub:$i.xhtml#',
        ),
    ],
  );
  @override
  Future<FlowChapter> loadChapter(int index) async => document.chapters[index];
  @override
  Future<void> close() async {}
}

class _Original implements EpubOriginal {
  @override
  bool get fixed => false;
  @override
  Uri get location => Uri.parse('fbooks://test/chapter');
  @override
  Future<void> close() async {}
  @override
  FlowLinkTarget? linkAt(int id) => null;
  @override
  Future<OriginalResource?> read(Uri url) async => null;
}

class _FixedOriginal extends _Original {
  @override
  bool get fixed => true;
}

class _Preview extends _Original implements Kf8Preview {
  _Preview([this.chapter]);

  final FlowChapter? chapter;

  @override
  String get chapterKey => 'mobi:a.html';
  @override
  String get revision =>
      chapter == null ? 'test' : FlowTextIndex(chapter!).revision;
  @override
  late final FlowOriginalOffsets? offsets = chapter == null
      ? null
      : FlowOriginalOffsets.match(chapter!, chapter!.text);
}
