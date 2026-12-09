import 'dart:async';
import 'dart:ui' as ui;

import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_painter.dart';
import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_shader_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ui.Image page(Color color) {
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
      .drawRect(const Rect.fromLTWH(0, 0, 16, 16), Paint()..color = color);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(16, 16);
  picture.dispose();
  return image;
}

CurlTurnPages pages() =>
    CurlTurnPages(current: page(Colors.white), target: page(Colors.amber));

void main() {
  for (final raw in [false, true]) {
    testWidgets('released loading curl never flashes late pages raw=$raw', (
      tester,
    ) async {
      final pending = Completer<CurlTurnPages?>();
      final turns = <int>[];
      await tester.pumpWidget(
        _app(
          onTurn: turns.add,
          rawDrag: raw,
          allowDiagonalStart: raw,
          prepare: (_) => pending.future,
        ),
      );
      final drag = await tester.startGesture(const Offset(350, 100));
      await drag.moveTo(const Offset(230, 190));
      // 普通识别器仍走横向门槛，使用共同的已识别位移作为异步准备前置。
      await drag.moveTo(const Offset(100, 270));
      await tester.pump();
      await drag.up();
      await tester.pump();
      final late = pages();
      pending.complete(late);
      await tester.pump();
      expect(find.byKey(const Key('reader-page-curl')), findsNothing);
      expect(late.current.debugDisposed, isTrue);
      expect(late.target.debugDisposed, isTrue);
      expect(turns, isEmpty);
      await tester.pumpAndSettle();
    });
  }

  testWidgets(
    'new diagonal drag owns its pages while older preparation finishes',
    (tester) async {
      final pending = Completer<CurlTurnPages?>();
      final turns = <int>[];
      var prepared = 0;
      await tester.pumpWidget(
        _app(
          onTurn: turns.add,
          rawDrag: true,
          allowDiagonalStart: true,
          prepare: (_) =>
              ++prepared == 1 ? pending.future : Future.value(pages()),
        ),
      );
      final first = await tester.startGesture(const Offset(350, 100));
      await first.moveTo(const Offset(230, 260));
      await tester.pump();
      await first.up();
      await tester.pump();
      final second = await tester.startGesture(const Offset(350, 100));
      await second.moveTo(const Offset(230, 260));
      await tester.pump();
      expect(prepared, 2);
      final painter =
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('reader-page-curl')),
                  )
                  .painter!
              as CurlPainter;
      final late = pages();
      pending.complete(late);
      await tester.pump();
      final after =
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('reader-page-curl')),
                  )
                  .painter!
              as CurlPainter;
      expect(identical(after.images.first, painter.images.first), isTrue);
      expect(late.current.debugDisposed, isTrue);
      expect(turns, isEmpty);
      await second.cancel();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'held diagonal reversals keep one prepared surface and never commit',
    (tester) async {
      final turns = <int>[];
      var prepared = 0;
      await tester.pumpWidget(
        _app(
          onTurn: turns.add,
          rawDrag: true,
          allowDiagonalStart: true,
          prepare: (_) async {
            prepared++;
            return CurlTurnPages(
              current: page(Colors.white),
              target: page(Colors.amber),
              paperBounds: const Rect.fromLTWH(0, 200, 390, 300),
            );
          },
        ),
      );
      final drag = await tester.startGesture(const Offset(350, 230));
      await drag.moveTo(const Offset(280, 300));
      await tester.pump();
      final element = find
          .byKey(const Key('reader-page-curl'))
          .evaluate()
          .single;
      final image =
          (tester
                      .widget<CustomPaint>(
                        find.byKey(const Key('reader-page-curl')),
                      )
                      .painter!
                  as CurlPainter)
              .images
              .first;
      for (final point in [
        const Offset(250, 180),
        const Offset(230, 450),
        const Offset(280, 210),
        const Offset(240, 540),
        const Offset(300, 180),
      ]) {
        await drag.moveTo(point);
        await tester.pump(const Duration(milliseconds: 8));
        expect(
          identical(
            find.byKey(const Key('reader-page-curl')).evaluate().single,
            element,
          ),
          isTrue,
        );
        final painter =
            tester
                    .widget<CustomPaint>(
                      find.byKey(const Key('reader-page-curl')),
                    )
                    .painter!
                as CurlPainter;
        expect(identical(painter.images.first, image), isTrue);
        expect(painter.progress.isFinite, isTrue);
        expect(painter.tilt!.isFinite, isTrue);
        expect(turns, isEmpty);
      }
      expect(prepared, 1);
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(turns, isEmpty);
    },
  );

  for (final rtl in [false, true]) {
    testWidgets(
      'portrait diagonal start waits for horizontal intent rtl=$rtl',
      (tester) async {
        tester.view.physicalSize = const Size(800, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final turns = <int>[];
        await tester.pumpWidget(
          _app(
            onTurn: turns.add,
            rawDrag: true,
            rtl: rtl,
            allowDiagonalStart: true,
          ),
        );
        await tester.pumpAndSettle();
        final start = Offset(rtl ? 40 : 350, 100);
        final sign = rtl ? 1.0 : -1.0;
        final drag = await tester.startGesture(start);
        await drag.moveTo(start + Offset(sign * 12, 24));
        await tester.pump();
        expect(find.byKey(const Key('reader-page-curl')), findsNothing);
        await drag.moveTo(start + Offset(sign * 60, 100));
        await tester.pump();
        expect(find.byKey(const Key('reader-page-curl')), findsOneWidget);
        expect(turns, isEmpty);
        // 停驻后松手，不用快速甩动速度绕过横移不足的回弹保护。
        await tester.pump(const Duration(milliseconds: 100));
        await drag.up(timeStamp: const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(turns, isEmpty);
      },
    );
  }

  testWidgets(
    'portrait diagonal opt-in ignores vertical drift and keeps default gating',
    (tester) async {
      final turns = <int>[];
      for (final allow in [false, true]) {
        await tester.pumpWidget(
          _app(
            onTurn: turns.add,
            rawDrag: true,
            allowDiagonalStart: allow,
            revision: allow,
          ),
        );
        final drag = await tester.startGesture(const Offset(350, 100));
        await drag.moveBy(const Offset(-6, 180));
        await tester.pump();
        expect(find.byKey(const Key('reader-page-curl')), findsNothing);
        await drag.cancel();
        await tester.pumpAndSettle();
        expect(turns, isEmpty);
      }
    },
  );

  for (final rtl in [false, true]) {
    for (final direction in [1, -1]) {
      testWidgets(
        'portrait diagonal commits only after enough horizontal travel rtl=$rtl direction=$direction',
        (tester) async {
          final turns = <int>[];
          await tester.pumpWidget(
            _app(
              onTurn: turns.add,
              rawDrag: true,
              rtl: rtl,
              allowDiagonalStart: true,
            ),
          );
          final sign = direction * (rtl ? 1.0 : -1.0);
          final start = Offset(sign < 0 ? 350 : 40, 100);
          final drag = await tester.startGesture(start);
          await drag.moveTo(start + Offset(sign * 12, 24));
          await tester.pump();
          expect(find.byKey(const Key('reader-page-curl')), findsNothing);
          await drag.moveTo(start + Offset(sign * 280, 320));
          await tester.pump();
          expect(find.byKey(const Key('reader-page-curl')), findsOneWidget);
          expect(turns, isEmpty);
          await tester.pump(const Duration(milliseconds: 100));
          await drag.up(timeStamp: const Duration(milliseconds: 100));
          await tester.pumpAndSettle();
          expect(turns, [direction]);
        },
      );
    }
  }

  for (final raw in [false, true]) {
    for (final y in [100.0, 600.0]) {
      testWidgets(
        'letterbox horizontal curl has no false vertical pull raw=$raw y=$y',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetDevicePixelRatio);
          tester.view.physicalSize = const Size(800, 900);
          addTearDown(tester.view.resetPhysicalSize);
          final turns = <int>[];
          await tester.pumpWidget(
            _app(
              onTurn: turns.add,
              rawDrag: raw,
              prepare: (_) async => CurlTurnPages(
                current: page(Colors.white),
                target: page(Colors.amber),
                paperBounds: const Rect.fromLTWH(0, 200, 390, 300),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final drag = await tester.startGesture(Offset(350, y));
          await drag.moveBy(const Offset(-25, 0));
          await tester.pump();
          final painter =
              tester
                      .widget<CustomPaint>(
                        find.byKey(const Key('reader-page-curl')),
                      )
                      .painter!
                  as CurlPainter;
          expect(painter.tilt, closeTo(0, .0001));
          expect(turns, isEmpty);
          await drag.cancel();
          await tester.pumpAndSettle();
          expect(turns, isEmpty);
        },
      );
    }
  }

  for (final rtl in [false, true]) {
    testWidgets(
      'forward curl starts with displacement from either half rtl=$rtl',
      (tester) async {
        final progress = <double>[];
        for (final x in [125.0, 350.0]) {
          await tester.pumpWidget(_app(onTurn: (_) {}, rtl: rtl, revision: x));
          final drag = await tester.startGesture(
            Offset(rtl ? 390 - x : x, 300),
          );
          await drag.moveBy(Offset(rtl ? 25 : -25, 0));
          await tester.pump();
          final painter =
              tester
                      .widget<CustomPaint>(
                        find.byKey(const Key('reader-page-curl')),
                      )
                      .painter!
                  as CurlPainter;
          progress.add(painter.progress);
          await drag.cancel();
          await tester.pumpAndSettle();
        }
        expect(progress.first, closeTo(progress.last, .001));
        expect(progress.first, lessThan(.2));
      },
    );
  }

  testWidgets('drag leaving portrait paper stops vertical pull at its edge', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        onTurn: (_) {},
        prepare: (_) async => CurlTurnPages(
          current: page(Colors.white),
          target: page(Colors.amber),
          paperBounds: const Rect.fromLTWH(0, 200, 390, 300),
        ),
      ),
    );
    final drag = await tester.startGesture(const Offset(350, 230));
    await drag.moveTo(const Offset(280, 200));
    await tester.pump();
    CurlPainter current() =>
        tester
                .widget<CustomPaint>(find.byKey(const Key('reader-page-curl')))
                .painter!
            as CurlPainter;
    final edge = current();
    await drag.moveTo(const Offset(280, 100));
    await tester.pump();
    expect(current().progress, closeTo(edge.progress, .0001));
    expect(current().tilt, closeTo(edge.tilt!, .0001));
    await drag.moveTo(const Offset(280, 200));
    await tester.pump();
    expect(current().progress, closeTo(edge.progress, .0001));
    await drag.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Shader renders turns and switching renderer cancels an active turn',
    (tester) async {
      final turns = <int>[];
      await tester.pumpWidget(
        _app(onTurn: turns.add, renderer: PageCurlRenderer.shader),
      );
      await tester.runAsync(() async {
        await ui.FragmentProgram.fromAsset(curlShaderAsset);
      });
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(350, 300), const Offset(-270, 0));
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(40, 300), const Offset(270, 0));
      await tester.pumpAndSettle();
      expect(turns, [1, -1]);
      turns.clear();
      final drag = await tester.startGesture(const Offset(350, 300));
      await drag.moveBy(const Offset(-270, 0));
      await tester.pump();
      final paint = tester.widget<CustomPaint>(
        find.byKey(const Key('reader-page-curl')),
      );
      expect(paint.painter, isA<CurlShaderPainter>());
      expect(turns, isEmpty);
      await tester.pumpWidget(_app(onTurn: turns.add));
      await drag.up();
      await tester.pumpAndSettle();
      expect(turns, isEmpty);
      expect(find.byKey(const Key('reader-page-curl')), findsNothing);
      await tester.dragFrom(const Offset(350, 300), const Offset(-270, 0));
      await tester.pumpAndSettle();
      expect(turns, [1]);
      expect(tester.takeException(), isNull);
    },
  );

  for (final rtl in [false, true]) {
    testWidgets('horizontal slide follows dragging and commits in RTL=$rtl', (
      tester,
    ) async {
      final turns = <int>[];
      await tester.pumpWidget(_app(onTurn: turns.add, slide: true, rtl: rtl));
      final start = rtl ? const Offset(40, 300) : const Offset(350, 300);
      final delta = rtl ? const Offset(270, 0) : const Offset(-270, 0);
      final drag = await tester.startGesture(start);
      await drag.moveBy(delta);
      await tester.pump();
      expect(find.byKey(const Key('reader-page-slide')), findsOneWidget);
      expect(find.byKey(const Key('reader-page-curl')), findsNothing);
      expect(turns, isEmpty);
      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byKey(const Key('reader-page-slide')),
          matching: find.byType(CustomPaint),
          matchRoot: true,
        ),
      );
      final recorder = ui.PictureRecorder();
      paint.painter!.paint(Canvas(recorder), const Size(390, 700));
      final picture = recorder.endRecording();
      final image = picture.toImageSync(390, 700);
      final pixels = await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      final data = pixels!.buffer.asUint8List();
      for (final x in [30, 350]) {
        final color = (x < 195) == rtl ? Colors.amber : Colors.white;
        expect(data.sublist((300 * 390 + x) * 4, (300 * 390 + x) * 4 + 4), [
          (color.r * 255).round(),
          (color.g * 255).round(),
          (color.b * 255).round(),
          255,
        ]);
      }
      image.dispose();
      picture.dispose();
      await drag.up();
      await tester.pumpAndSettle();
      expect(turns, [1]);
      await tester.dragFrom(start + delta, -delta);
      await tester.pumpAndSettle();
      expect(turns, [1, -1]);
    });
  }

  testWidgets('switching slide mode cancels asynchronous preparation', (
    tester,
  ) async {
    final pending = Completer<CurlTurnPages?>();
    final turns = <int>[];
    await tester.pumpWidget(
      _app(onTurn: turns.add, slide: true, prepare: (_) => pending.future),
    );
    await tester.dragFrom(const Offset(350, 300), const Offset(-270, 0));
    await tester.pumpWidget(_app(onTurn: turns.add, slide: false));
    final latePages = pages();
    pending.complete(latePages);
    await tester.pumpAndSettle();
    expect(turns, isEmpty);
    expect(latePages.current.debugDisposed, isTrue);
  });

  testWidgets('trackpad pan turns a page and pinch cancels the turn', (
    tester,
  ) async {
    final turns = <int>[];
    await tester.pumpWidget(_app(onTurn: turns.add));
    final pan = await tester.createGesture(kind: ui.PointerDeviceKind.trackpad);
    await pan.panZoomStart(const Offset(350, 300));
    await pan.panZoomUpdate(
      const Offset(350, 300),
      pan: const Offset(-260, 10),
    );
    await tester.pumpAndSettle();
    expect(turns, isEmpty);
    await pan.panZoomEnd();
    await tester.pumpAndSettle();
    expect(turns, [1]);
    final pinch = await tester.createGesture(
      kind: ui.PointerDeviceKind.trackpad,
    );
    await pinch.panZoomStart(const Offset(350, 300));
    await pinch.panZoomUpdate(
      const Offset(350, 300),
      pan: const Offset(-220, 10),
    );
    await tester.pumpAndSettle();
    await pinch.panZoomUpdate(
      const Offset(350, 300),
      pan: const Offset(-240, 10),
      scale: 1.2,
    );
    await pinch.panZoomEnd();
    await tester.pumpAndSettle();
    expect(turns, [1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL turns advance rightward and preserve backward navigation', (
    tester,
  ) async {
    final turns = <int>[];
    await tester.pumpWidget(_app(onTurn: turns.add, rtl: true));
    await tester.dragFrom(const Offset(30, 300), const Offset(290, 20));
    await tester.pumpAndSettle();
    expect(turns, [1]);
    await tester.dragFrom(const Offset(360, 300), const Offset(-290, 20));
    await tester.pumpAndSettle();
    expect(turns, [1, -1]);
  });

  testWidgets(
    'raw dragging works beside a scale recognizer and two fingers cancel the turn',
    (tester) async {
      final turns = <int>[];
      await tester.pumpWidget(
        _app(
          onTurn: turns.add,
          rawDrag: true,
          child: GestureDetector(
            onScaleUpdate: (_) {},
            child: const ColoredBox(color: Colors.white),
          ),
        ),
      );
      final first = await tester.startGesture(
        const Offset(360, 300),
        pointer: 1,
      );
      await first.moveTo(const Offset(140, 320));
      await tester.pump();
      expect(find.byKey(const Key('reader-page-curl')), findsOneWidget);
      final second = await tester.startGesture(
        const Offset(210, 350),
        pointer: 2,
      );
      await tester.pump();
      await second.up();
      await first.up();
      await tester.pumpAndSettle();
      expect(turns, isEmpty);
      final next = await tester.startGesture(const Offset(360, 300));
      await next.moveTo(const Offset(60, 320));
      await tester.pump();
      await next.up();
      await tester.pumpAndSettle();
      expect(turns, [1]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'replacing a viewport keeps its controller bound to the new state',
    (tester) async {
      final controller = PageCurlController();
      final turns = <int>[];
      await tester.pumpWidget(
        _app(
          onTurn: turns.add,
          controller: controller,
          viewportKey: const ValueKey('before-layout-change'),
        ),
      );
      await tester.pumpWidget(
        _app(
          onTurn: turns.add,
          controller: controller,
          viewportKey: const ValueKey('after-layout-change'),
        ),
      );
      final turn = controller.turn(1);
      await tester.pumpAndSettle();
      await turn;
      expect(turns, [1]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'button controller uses the same release and commits a landing image once',
    (tester) async {
      final controller = PageCurlController();
      final turns = <int>[];
      var commits = 0;
      await tester.pumpWidget(
        _app(
          onTurn: turns.add,
          controller: controller,
          prepare: (_) async => CurlTurnPages(
            current: page(Colors.white),
            target: page(Colors.blue),
            onCommit: () => commits++,
          ),
        ),
      );
      final turn = controller.turn(1);
      await tester.pump();
      expect(turns, isEmpty);
      expect(commits, 0);
      await tester.pumpAndSettle();
      await turn;
      expect(turns, [1]);
      expect(commits, 1);
    },
  );

  testWidgets(
    'reduced motion commits at release without a settling animation',
    (tester) async {
      final turns = <int>[];
      await tester.pumpWidget(_app(onTurn: turns.add, reducedMotion: true));
      final drag = await tester.startGesture(const Offset(360, 300));
      await drag.moveTo(const Offset(90, 310));
      await tester.pump();
      expect(turns, isEmpty);
      await drag.up();
      await tester.pump();
      expect(turns, [1]);
      expect(find.byKey(const Key('reader-page-curl')), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    'commits only at release completion and supports backward turns',
    (tester) async {
      final turns = <int>[];
      await tester.pumpWidget(_app(onTurn: turns.add));
      final drag = await tester.startGesture(const Offset(360, 300));
      await drag.moveTo(const Offset(90, 310));
      await tester.pump();
      expect(find.byKey(const Key('reader-page-curl')), findsOneWidget);
      expect(turns, isEmpty);
      await drag.up();
      await tester.pump();
      expect(turns, isEmpty);
      await tester.pumpAndSettle();
      expect(turns, [1]);
      final back = await tester.startGesture(const Offset(30, 300));
      await back.moveTo(const Offset(320, 310));
      await tester.pump();
      expect(turns, [1]);
      await back.up();
      await tester.pumpAndSettle();
      expect(turns, [1, -1]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'pointer cancellation and short parked drag keep the source page',
    (tester) async {
      final turns = <int>[];
      await tester.pumpWidget(_app(onTurn: turns.add));
      final drag = await tester.startGesture(const Offset(360, 300));
      await drag.moveTo(const Offset(100, 340));
      await tester.pump();
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(turns, isEmpty);
      final short = await tester.startGesture(const Offset(360, 300));
      await short.moveTo(
        const Offset(300, 305),
        timeStamp: const Duration(milliseconds: 30),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await short.up(timeStamp: const Duration(milliseconds: 230));
      await tester.pumpAndSettle();
      expect(turns, isEmpty);
      expect(find.byKey(const Key('reader-page-curl')), findsNothing);
    },
  );

  testWidgets(
    'late loading, failed preparation and retry never commit stale pages',
    (tester) async {
      final turns = <int>[];
      final pending = Completer<CurlTurnPages?>();
      await tester.pumpWidget(
        _app(onTurn: turns.add, prepare: (_) => pending.future),
      );
      await tester.dragFrom(const Offset(360, 300), const Offset(-260, 10));
      pending.complete(pages());
      await tester.pumpAndSettle();
      expect(turns, isEmpty);
      await tester.pumpWidget(
        _app(onTurn: turns.add, prepare: (_) async => throw StateError('load')),
      );
      await tester.dragFrom(const Offset(360, 300), const Offset(-260, 10));
      await tester.pumpAndSettle();
      expect(turns, isEmpty);
      await tester.pumpWidget(_app(onTurn: turns.add));
      await tester.dragFrom(const Offset(360, 300), const Offset(-260, 10));
      await tester.pumpAndSettle();
      expect(turns, [1]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('layout revision or unmount invalidates a pending turn', (
    tester,
  ) async {
    final turns = <int>[];
    await tester.pumpWidget(_app(onTurn: turns.add));
    await tester.dragFrom(const Offset(360, 300), const Offset(-260, 10));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pumpWidget(_app(onTurn: turns.add, revision: 1));
    await tester.pumpAndSettle();
    expect(turns, isEmpty);
    final pending = Completer<CurlTurnPages?>();
    await tester.pumpWidget(
      _app(onTurn: turns.add, prepare: (_) => pending.future),
    );
    await tester.dragFrom(const Offset(360, 300), const Offset(-260, 10));
    await tester.pumpWidget(const SizedBox());
    final latePages = pages();
    pending.complete(latePages);
    await tester.pump();
    expect(turns, isEmpty);
    expect(latePages.current.debugDisposed, isTrue);
    expect(latePages.target.debugDisposed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a new drag takes over release and can cancel without double committing',
    (tester) async {
      final turns = <int>[];
      await tester.pumpWidget(_app(onTurn: turns.add));
      final first = await tester.startGesture(const Offset(360, 300));
      await first.moveTo(const Offset(170, 320));
      await tester.pump();
      await first.up();
      await tester.pump(const Duration(milliseconds: 20));
      final second = await tester.startGesture(const Offset(150, 320));
      await second.moveTo(const Offset(380, 320));
      await tester.pump();
      await second.cancel();
      await tester.pumpAndSettle();
      expect(turns, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final rawDrag in [false, true]) {
    for (final direction in TextDirection.values) {
      testWidgets(
        'iOS route back gesture excludes curl with rawDrag=$rawDrag and $direction',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 700);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final navigator = GlobalKey<NavigatorState>();
          final turns = <int>[];
          var prepared = 0;
          await tester.pumpWidget(
            MaterialApp(
              navigatorKey: navigator,
              theme: ThemeData(platform: TargetPlatform.iOS),
              builder: (context, child) =>
                  Directionality(textDirection: direction, child: child!),
              home: const Scaffold(body: Text('Library')),
            ),
          );
          final route = MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: PageCurlViewport(
                revision: 0,
                rawDrag: rawDrag,
                paperColor: Colors.white,
                prepareTurn: (_) async {
                  prepared++;
                  return pages();
                },
                onTurn: turns.add,
                child: const ColoredBox(color: Colors.white),
              ),
            ),
          );
          unawaited(navigator.currentState!.push(route));
          await tester.pumpAndSettle();
          expect(route.popGestureEnabled, isTrue);
          final start = direction == TextDirection.ltr
              ? const Offset(1, 300)
              : const Offset(389, 300);
          final intoPage = direction == TextDirection.ltr
              ? const Offset(100, 0)
              : const Offset(-100, 0);
          final back = await tester.startGesture(start);
          await back.moveTo(start + intoPage);
          await tester.pump();
          expect(route.popGestureInProgress, isTrue);
          expect(prepared, 0);
          expect(find.byKey(const Key('reader-page-curl')), findsNothing);
          await back.moveTo(start);
          await back.up();
          await tester.pumpAndSettle();
          expect(route.isCurrent, isTrue);
          expect(turns, isEmpty);
          await tester.dragFrom(const Offset(350, 300), const Offset(-280, 0));
          await tester.pumpAndSettle();
          expect(turns, [1]);
          expect(prepared, 1);
          await tester.dragFrom(start, intoPage * 3);
          await tester.pumpAndSettle();
          expect(route.isCurrent, isFalse);
          expect(prepared, 1);
          expect(turns, [1]);
        },
      );
    }

    testWidgets('offset reader reserves window edges with rawDrag=$rawDrag', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 700);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final turns = <int>[];
      await tester.pumpWidget(
        _offsetViewport(turns.add, rawDrag: rawDrag, reservedEdges: 24),
      );
      await tester.dragFrom(const Offset(789, 300), const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(turns, isEmpty);
      await tester.dragFrom(const Offset(750, 300), const Offset(-260, 0));
      await tester.pumpAndSettle();
      expect(turns, [1]);
      await tester.dragFrom(const Offset(410, 300), const Offset(270, 0));
      await tester.pumpAndSettle();
      expect(turns, [1, -1]);
    });
  }

  testWidgets('iOS first route keeps edge page turns without a back route', (
    tester,
  ) async {
    final turns = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: PageCurlViewport(
          revision: 0,
          rawDrag: true,
          prepareTurn: (_) async => pages(),
          onTurn: turns.add,
          paperColor: Colors.white,
          child: const ColoredBox(color: Colors.white),
        ),
      ),
    );
    await tester.dragFrom(const Offset(1, 300), const Offset(650, 0));
    await tester.pumpAndSettle();
    expect(turns, [-1]);
  });

  testWidgets('offset reader accepts drags without system gesture insets', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 700);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final turns = <int>[];
    await tester.pumpWidget(_offsetViewport(turns.add));
    await tester.dragFrom(const Offset(750, 300), const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(turns, [1]);
  });

  testWidgets(
    'reserves Android system back edges and keeps interior page drags',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 700);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final turns = <int>[];
      await tester.pumpWidget(_app(onTurn: turns.add, reservedEdges: 24));
      await tester.dragFrom(const Offset(389, 300), const Offset(-280, 10));
      await tester.pumpAndSettle();
      expect(turns, isEmpty);
      await tester.dragFrom(const Offset(350, 300), const Offset(-260, 10));
      await tester.pumpAndSettle();
      expect(turns, [1]);
    },
  );
}

Widget _app({
  required ValueChanged<int> onTurn,
  Object revision = 0,
  Future<CurlTurnPages?> Function(int)? prepare,
  double reservedEdges = 0,
  bool reducedMotion = false,
  bool rtl = false,
  bool rawDrag = false,
  bool allowDiagonalStart = false,
  bool slide = false,
  PageCurlRenderer renderer = PageCurlRenderer.mesh,
  PageCurlController? controller,
  Key? viewportKey,
  Widget? child,
}) => MaterialApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 390,
      height: 700,
      child: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 700),
          disableAnimations: reducedMotion,
          systemGestureInsets: EdgeInsets.symmetric(horizontal: reservedEdges),
        ),
        child: PageCurlViewport(
          key: viewportKey,
          revision: revision,
          rtl: rtl,
          rawDrag: rawDrag,
          allowDiagonalStart: allowDiagonalStart,
          slide: slide,
          renderer: renderer,
          controller: controller,
          paperColor: Colors.white,
          prepareTurn: prepare ?? (_) async => pages(),
          onTurn: onTurn,
          child: child ?? const ColoredBox(color: Colors.white),
        ),
      ),
    ),
  ),
);

Widget _offsetViewport(
  ValueChanged<int> onTurn, {
  bool rawDrag = false,
  double reservedEdges = 0,
}) => MaterialApp(
  home: Align(
    alignment: Alignment.topLeft,
    child: Padding(
      padding: const EdgeInsets.only(left: 400),
      child: SizedBox(
        width: 390,
        height: 700,
        child: MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 700),
            systemGestureInsets: EdgeInsets.symmetric(
              horizontal: reservedEdges,
            ),
          ),
          child: PageCurlViewport(
            revision: 0,
            rawDrag: rawDrag,
            paperColor: Colors.white,
            prepareTurn: (_) async => pages(),
            onTurn: onTurn,
            child: const ColoredBox(color: Colors.white),
          ),
        ),
      ),
    ),
  ),
);
