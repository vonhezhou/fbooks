import 'dart:async';

import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'epub_open_performance_recorder.dart';

Element? _cover(String publicationId) {
  Element? found;
  void visit(Element element) {
    if (element.widget case PublicationCover(publication: final book)
        when book.id == publicationId) {
      found = element;
    }
    element.visitChildElements(visit);
  }

  final root = WidgetsBinding.instance.rootElement;
  if (root != null) visit(root);
  return found;
}

bool _coverHit(String publicationId, Offset point) {
  final cover = _cover(publicationId);
  final box = cover?.findRenderObject();
  if (cover == null ||
      box is! RenderBox ||
      !box.hasSize ||
      !(box.localToGlobal(Offset.zero) & box.size).contains(point)) {
    return false;
  }
  final result = HitTestResult();
  RendererBinding.instance.hitTestInView(result, point, View.of(cover).viewId);
  return result.path.any((entry) {
    RenderObject? object = entry.target is RenderObject
        ? entry.target as RenderObject
        : null;
    while (object != null) {
      if (identical(object, box)) return true;
      object = object.parent;
    }
    return false;
  });
}

Future<void> awaitEpubProbeViewport() async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (WidgetsBinding
      .instance
      .platformDispatcher
      .views
      .first
      .physicalSize
      .isEmpty) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('Native viewport unavailable');
    }
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

/// 保留同一棵 App／Provider 树，只替换当前轮的封面事件观察者。
class EpubOpenProbeInput {
  PointerDownEventListener? _down;
  PointerUpEventListener? _up;
  PointerCancelEventListener? _cancel;
  bool _mounted = false;
  bool _measuring = false;

  Widget _wrap(Widget app) => Listener(
    onPointerDown: (event) => _down?.call(event),
    onPointerUp: (event) => _up?.call(event),
    onPointerCancel: (event) => _cancel?.call(event),
    child: app,
  );
}

/// 仅观察真实点击与正式页面，不以 provider read 或程序 onTap 触发阅读。
Future<void> runEpubOpenProbe({
  Widget? app,
  EpubOpenProbeInput? input,
  required EpubOpenPerformanceRecorder recorder,
  required ReadingLocator locator,
  required void Function(String, Map<String, Object?>) write,
  required List<String> errors,
  Future<void> Function()? beforeArm,
  bool throwOnError = false,
}) async {
  final targetInput = input ?? EpubOpenProbeInput();
  if (targetInput._measuring ||
      (app == null && !targetInput._mounted) ||
      (app != null && targetInput._mounted)) {
    throw StateError('Invalid probe input lifecycle');
  }
  targetInput._measuring = true;
  final events = <Map<String, Object?>>[];
  PointerDownEvent? down;
  bool armed = false;
  final completion = recorder.completed.then<Object?>(
    (_) => null,
    onError: (Object error, StackTrace stack) => error,
  );
  recorder.start();
  targetInput._cancel = (_) => down = null;
  targetInput._down = (event) {
    if (!armed || !_coverHit(recorder.publicationId, event.position)) {
      return;
    }
    down = event;
    events.add({
      'event': 'down',
      'atUs': recorder.monotonicUs,
      'pointer': event.pointer,
      'kind': event.kind.name,
    });
  };
  targetInput._up = (event) {
    final atUs = recorder.monotonicUs;
    final start = down;
    if (!armed ||
        start == null ||
        start.pointer != event.pointer ||
        start.kind != event.kind ||
        (event.position - start.position).distance > kTouchSlop ||
        !_coverHit(recorder.publicationId, event.position)) {
      return;
    }
    armed = false;
    events.add({
      'event': 'up',
      'atUs': atUs,
      'pointer': event.pointer,
      'kind': event.kind.name,
    });
    recorder.acceptCoverTap(
      atUs: atUs,
      pointer: event.pointer,
      kind: event.kind.name,
    );
  };
  if (app != null) {
    targetInput._mounted = true;
    runApp(targetInput._wrap(app));
  }
  try {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    bool libraryVisible() {
      final cover = _cover(recorder.publicationId);
      final route = cover == null ? null : ModalRoute.of(cover);
      // 返回过程中封面已经可命中，但坐标仍在移动；原生点击只能使用归位后的坐标。
      if (route != null &&
          (!route.isCurrent ||
              (route.animation != null &&
                  route.animation!.status != AnimationStatus.completed) ||
              (route.secondaryAnimation != null &&
                  route.secondaryAnimation!.status !=
                      AnimationStatus.dismissed))) {
        return false;
      }
      final box = cover?.findRenderObject();
      return box is RenderBox &&
          box.hasSize &&
          _coverHit(
            recorder.publicationId,
            box.localToGlobal(box.size.center(Offset.zero)),
          );
    }

    while (!recorder.clockPrepared || !libraryVisible()) {
      if (recorder.failure != null) throw recorder.failure!;
      if (DateTime.now().isAfter(deadline)) {
        throw StateError('Library calibration timeout');
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    await beforeArm?.call();
    final cover = _cover(recorder.publicationId)!;
    final box = cover.findRenderObject() as RenderBox;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    if (!_coverHit(recorder.publicationId, center)) {
      throw StateError('Library cover is obscured');
    }
    armed = true;
    write('ready.json', {
      'x': center.dx,
      'y': center.dy,
      'devicePixelRatio': View.of(cover).devicePixelRatio,
      'readerWorkStarts': recorder.readerWorkStarts(),
      'locator': ReadingLocatorCodec.encode(locator).value,
    });
    final error = await completion.timeout(const Duration(seconds: 30));
    write('report.json', {
      ...recorder.report(),
      'events': events,
      'readerWorkStarts': recorder.readerWorkStarts(),
      'frameworkErrors': errors,
      'completionError': error?.toString(),
    });
  } catch (error, stack) {
    write('report.json', {
      ...recorder.report(),
      'events': events,
      'frameworkErrors': errors,
      'probeError': error.toString(),
      'stack': stack.toString(),
    });
    if (throwOnError) rethrow;
  } finally {
    targetInput._down = null;
    targetInput._up = null;
    targetInput._cancel = null;
    targetInput._measuring = false;
    recorder.dispose();
  }
}
