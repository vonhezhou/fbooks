import 'dart:ui' as ui;

import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/epub_open_performance_recorder.dart';
import '../../tool/epub_open_probe_host.dart';

final position = TextRange(
  chapterKey: 'chapter',
  revision: 'revision',
  start: 20,
  end: 20,
);
final book = Publication(
  id: 'book',
  title: 'Book',
  format: PublicationFormat.epub,
  source: const LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Local',
  ),
  assets: const [],
);

// 引擎时钟是外部边界；这里只注入校准帧，不伪造正文或测量通过。
void calibrate() {
  ui.PlatformDispatcher.instance.onReportTimings!([
    for (var n = 1; n <= 2; n++)
      ui.FrameTiming(
        vsyncStart: n * 1000,
        buildStart: n * 1000,
        buildFinish: n * 1000 + 10,
        rasterStart: n * 1000 + 20,
        rasterFinish: n * 1000 + 30,
        rasterFinishWallTime: DateTime.now().microsecondsSinceEpoch,
      ),
  ]);
}

EpubOpenPerformanceRecorder recorder() => EpubOpenPerformanceRecorder(
  publicationId: 'book',
  expectedSource: position,
  readerWorkStarts: () => 0,
  root: () => WidgetsBinding.instance.rootElement,
  hasReadingSession: () => false,
);

void main() {
  testWidgets('返回动画仍移动封面时不得发布下一轮点击坐标', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final input = EpubOpenProbeInput();
    var arms = 0;
    Future<void> measure({Widget? app}) => runEpubOpenProbe(
      app: app,
      input: input,
      recorder: recorder(),
      locator: TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        textRange: position,
      ),
      errors: [],
      write: (_, _) {},
      beforeArm: () async {
        arms++;
        throw StateError('Stop before native input');
      },
    );
    final first = measure(
      app: MaterialApp(
        navigatorKey: navigator,
        onGenerateRoute: (_) => CupertinoPageRoute<void>(
          builder: (_) => Center(
            child: PublicationCover(publication: book, width: 100, height: 140),
          ),
        ),
      ),
    );
    await tester.pump();
    calibrate();
    await tester.pump(const Duration(milliseconds: 30));
    await first;
    navigator.currentState!.push(
      CupertinoPageRoute<void>(
        builder: (_) => const ColoredBox(color: Colors.white),
      ),
    );
    await tester.pumpAndSettle();
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final second = measure();
    calibrate();
    await tester.pump(const Duration(milliseconds: 30));
    expect(arms, 1, reason: '封面虽可命中，返回动画仍未结束');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 30));
    await second;
    expect(arms, 2);
  });

  testWidgets('再次装配量具保留同一棵App状态，禁止重挂载', (tester) async {
    final input = EpubOpenProbeInput();
    var counter = 0;
    StateSetter? update;
    final app = MaterialApp(
      home: StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('count:$counter'),
                PublicationCover(publication: book, width: 100, height: 140),
              ],
            ),
          );
        },
      ),
    );
    final reports = <Map<String, Object?>>[];
    Future<void> measure({Widget? widget}) => runEpubOpenProbe(
      app: widget,
      input: input,
      recorder: recorder(),
      locator: TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        textRange: position,
      ),
      errors: [],
      write: (_, value) => reports.add(value),
      beforeArm: () async => throw StateError('Stop before native input'),
    );
    final first = measure(widget: app);
    await tester.pump();
    calibrate();
    await tester.pump(const Duration(milliseconds: 30));
    await first;
    final element = tester.element(find.byType(StatefulBuilder));
    update!(() => counter++);
    await tester.pump();
    final second = measure();
    calibrate();
    await tester.pump(const Duration(milliseconds: 30));
    await second;
    expect(
      identical(tester.element(find.byType(StatefulBuilder)), element),
      isTrue,
    );
    expect(find.text('count:1'), findsOneWidget);
    expect(reports.length, 2);
    expect(reports.every((r) => r['measurementAccepted'] == false), isTrue);
    await expectLater(measure(widget: app), throwsStateError);
  });

  testWidgets('书库封面被覆盖时不能把后台树判为已返回', (tester) async {
    final covered = ValueNotifier(true);
    addTearDown(covered.dispose);
    var arms = 0;
    final measured = runEpubOpenProbe(
      app: MaterialApp(
        home: ValueListenableBuilder<bool>(
          valueListenable: covered,
          builder: (_, blocked, child) => Stack(
            children: [
              Center(
                child: PublicationCover(
                  publication: book,
                  width: 100,
                  height: 140,
                ),
              ),
              if (blocked)
                const Positioned.fill(child: ColoredBox(color: Colors.white)),
            ],
          ),
        ),
      ),
      recorder: recorder(),
      locator: TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        textRange: position,
      ),
      errors: [],
      write: (_, value) {},
      beforeArm: () async {
        arms++;
        throw StateError('Stop before native input');
      },
    );
    await tester.pump();
    calibrate();
    await tester.pump(const Duration(milliseconds: 100));
    expect(arms, 0);
    covered.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    await measured;
    expect(arms, 1);
  });
}
