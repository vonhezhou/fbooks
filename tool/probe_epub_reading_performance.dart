import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'epub_open_readable_frame.dart';
import 'epub_complex_reading_observation.dart';
import 'epub_reading_performance_metrics.dart';
import 'probe_epub_open_baseline.dart' as baseline;

Future<void> main() => baseline.runEpubOpenBaseline(
  longChapter: true,
  readingMode: const bool.fromEnvironment('FBOOKS_READING_SCROLL')
      ? TextReadingMode.scroll
      : null,
  complexReadingStart: const int.fromEnvironment(
    'FBOOKS_COMPLEX_READING_START',
    defaultValue: 52435,
  ),
  afterOpen: (context) => _ReadingProbe(context).run(),
);

// 与开书量具一样，只安装一个持久回调，不让已结束的采集持有正文或会话。
class _ReadingFrameHost {
  static final instance = _ReadingFrameHost();
  _ReadingProbe? active;
  var installed = false;
  void attach(_ReadingProbe probe) {
    if (active != null) throw StateError('Concurrent reading probe');
    active = probe;
    if (installed) return;
    installed = true;
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      active?._frame();
    });
  }
}

class _ReadingProbe {
  _ReadingProbe(this.context);
  final baseline.EpubOpenBaselineContext context;
  static const expectedGestures = int.fromEnvironment(
    'FBOOKS_READING_GESTURES',
    defaultValue: 30,
  );
  static const _protocolVersion = expectedGestures == 90 ? 4 : 3;
  static const _gestureMs = 350;
  static const _settleMs = 450;
  static const _positionMs = 4000;
  static const _initialMs = 4000;
  // 整组保护覆盖各次既有预算，避免在仍合法的单次证明期限内提前中止。
  static const _sceneMs =
      expectedGestures * (_gestureMs + _settleMs + _positionMs) + _initialMs;
  final _clock = Stopwatch();
  final _completed = Completer<void>();
  final _registrations = <EpubReadingFrameRegistration>[];
  final _timings = <EpubReadingFrameTiming>[];
  final _timedNumbers = <int>{};
  final _controlFrames = <int>[];
  final _rss = <Map<String, int>>[];
  final _gestures = <Map<String, Object?>>[];
  final _pointerEvents = <Map<String, Object?>>[];
  Map<String, Object?>? _previous;
  Map<String, Object?>? _hardwareBefore;
  Map<String, Object?> _lastStateDiagnostic = {};
  Timer? _deadline;
  Timer? _rssTimer;
  Timer? _settling;
  int? _pointer;
  int _lastFrame = -1;
  int? _sceneStartUs;
  int _observerUs = 0;
  int _stateObserverUs = 0;
  bool _attached = false;
  bool _recording = false;
  bool _busy = false;
  bool _closed = false;
  bool _finishing = false;

  Future<Map<String, Object?>?> _hardware() async => Platform.isIOS
      ? await const MethodChannel('fbooks.acceptance/identity')
            .invokeMapMethod<String, Object?>('performanceState')
      : null;

  void _write(String name, Map<String, Object?> value) {
    // 状态握手只写少量元数据，不能在每次翻页时同步重读原件或遍历缓存。
    final file = File('${context.root.path}/$name.tmp');
    file.writeAsStringSync(
      jsonEncode({
        'pid': pid,
        'instrumentationOnly': false,
        'eligibleForHardwareBaseline': false,
        'buildMode': kReleaseMode
            ? 'release'
            : (kProfileMode ? 'profile' : 'debug'),
        'sampleSha256': context.sourceDigest,
        'runDirectory': context.runDirectory,
        'longChapter': context.longChapter,
        'publicationId': context.publicationId,
        'readingProtocolVersion': _protocolVersion,
        'timingBudgets': {
          'nativeGestureMs': _gestureMs,
          'settleMs': _settleMs,
          'positionProofMs': _positionMs,
          'initialStateMs': _initialMs,
          'sceneDeadlineMs': _sceneMs,
          'timingDrainMs': 2000,
        },
        ...value,
      }),
    );
    file.renameSync('${context.root.path}/$name');
  }

  List<Element> _viewports() {
    final found = <Element>[];
    void visit(Element e) {
      if (e.widget case FlowContentViewport(previewOnly: false)) {
        var owned = false;
        e.visitAncestorElements((parent) {
          if (parent.widget case FlowReaderPage(:final publicationId)) {
            owned = publicationId == context.publicationId;
            return false;
          }
          return true;
        });
        if (owned) found.add(e);
      }
      e.visitChildElements(visit);
    }

    final root = WidgetsBinding.instance.rootElement;
    if (root != null) visit(root);
    return found;
  }

  String _identity(Map<String, Object?> state) =>
      jsonEncode(state['canonicalPosition']);

  Future<Map<String, Object?>?> _state({required bool readingPhase}) async {
    final started = _clock.elapsedMicroseconds;
    try {
      _lastStateDiagnostic = {
        'phase': 'checking',
        'atUs': _clock.elapsedMicroseconds,
      };
      if (SchedulerBinding.instance.hasScheduledFrame) {
        _lastStateDiagnostic['phase'] = 'scheduled-frame';
        return null;
      }
      final progress = await DriftReadingProgressRepository(context.database)
          .load(context.publicationId);
      final position = progress?.locator;
      if (position is! TextOffsetLocator || position.textRange == null) {
        _lastStateDiagnostic['phase'] = 'no-canonical-progress';
        return null;
      }
      final current = position.textRange!;
      _lastStateDiagnostic['canonicalPosition'] = {
        'chapterIndex': position.chapterIndex,
        'chapterKey': current.chapterKey,
        'revision': current.revision,
        'start': current.start,
        'end': current.end,
      };
      _lastStateDiagnostic['canonicalMovementObserved'] =
          _previous == null ||
          jsonEncode({
                'chapterIndex': position.chapterIndex,
                'chapterKey': current.chapterKey,
                'revision': current.revision,
                'start': current.start,
                'end': current.end,
              }) !=
              _identity(_previous!);
      // 异步存储读取期间可能发生章节重建；随后重新定位当前已装配的元素。
      if (SchedulerBinding.instance.hasScheduledFrame) {
        _lastStateDiagnostic['phase'] = 'scheduled-after-progress-read';
        return null;
      }
      final views = _viewports();
      if (views.length != 1) {
        _lastStateDiagnostic['phase'] = 'viewport-count:${views.length}';
        return null;
      }
      final element = views.single;
      final viewport = element.widget as FlowContentViewport;
      final box = element.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return null;
      final number = ui.PlatformDispatcher.instance.frameData.frameNumber;
      Map<String, Object?>? layout;
      _lastStateDiagnostic.addAll({
        'frameNumber': number,
        'pageIndex': viewport.snapshotController?.currentPageIndex,
        'lastRegisteredFrame': _lastFrame,
        'lastTimingFrame': _timings.isEmpty ? null : _timings.last.frameNumber,
      });
      final proof = observeEpubReadableFrame(
        root: WidgetsBinding.instance.rootElement!,
        publicationId: context.publicationId,
        expectedSource: position.textRange!,
        frameNumber: number,
        observedMonotonicUs: _clock.elapsedMicroseconds,
        onReadableSettings: (value) => layout = value,
        onUnavailable: (reason) =>
            _lastStateDiagnostic['proofRejection'] = reason,
        onDiagnostic: (value) => _lastStateDiagnostic['proofGeometry'] = value,
      );
      if (proof == null ||
          !proof.positionResolved ||
          !proof.sourceGlyphHit ||
          !proof.selectionRegistered ||
          !proof.navigationReady) {
        _lastStateDiagnostic['phase'] = 'readable-proof-unavailable';
        return null;
      }
      _lastStateDiagnostic['phase'] = 'readable-proof-ready';
      final bounds = box.localToGlobal(Offset.zero) & box.size;
      final range = position.textRange!;
      final complex =
          [
            'epub-open-complex',
            'epub-open-images',
            'epub-open-images-paged',
          ].contains(context.publicationId)
          ? observeEpubComplexContent(element)
          : null;
      if (!readingPhase &&
          complex != null &&
          (complex['tables'] == 0 || complex['decodedImages'] == 0)) {
        _lastStateDiagnostic['phase'] = 'complex-content-not-visible-decoded';
        _lastStateDiagnostic['complexContent'] = complex;
        return null;
      }
      return {
        'visibleComplex': ?complex,
        'locator': ReadingLocatorCodec.encode(position).value,
        // chapterId提示补齐不算翻页；必须是实际规范阅读位置发生变化。
        'canonicalPosition': {
          'chapterIndex': position.chapterIndex,
          'chapterKey': range.chapterKey,
          'revision': range.revision,
          'start': range.start,
          'end': range.end,
        },
        'frameNumber': number,
        // 页面证明先登记，raster须在最终报告中按同帧号完整核对。
        'timingPendingAtObservation':
            readingPhase && !_timedNumbers.contains(number),
        'positionProof': {
          'positionResolved': proof.positionResolved,
          'sourceGlyphHit': proof.sourceGlyphHit,
          'selectionRegistered': proof.selectionRegistered,
          'navigationReady': proof.navigationReady,
          'sourceChapterLength': proof.sourceChapterLength,
          'windowStart': layout!['windowStart'],
          'windowEnd': layout!['windowEnd'],
          'visibleSourceRange': {
            'chapterKey': proof.visibleSourceRange.chapterKey,
            'revision': proof.visibleSourceRange.revision,
            'start': proof.visibleSourceRange.start,
            'end': proof.visibleSourceRange.end,
          },
        },
        'pageIndex': viewport.snapshotController?.currentPageIndex,
        'mode': viewport.mode.name,
        'rightToLeft': viewport.rightToLeft,
        'refreshRateHz': View.of(element).display.refreshRate,
        'devicePixelRatio': View.of(element).devicePixelRatio,
        'startX':
            bounds.left +
            bounds.width *
                (viewport.mode == TextReadingMode.scroll
                    ? 0.5
                    : (viewport.rightToLeft ? 0.15 : 0.85)),
        'endX':
            bounds.left +
            bounds.width *
                (viewport.mode == TextReadingMode.scroll
                    ? 0.5
                    : (viewport.rightToLeft ? 0.85 : 0.15)),
        'startY':
            bounds.top +
            bounds.height *
                (viewport.mode == TextReadingMode.scroll ? 0.85 : 0.5),
        'endY':
            bounds.top +
            bounds.height *
                (viewport.mode == TextReadingMode.scroll ? 0.15 : 0.5),
      };
    } finally {
      _stateObserverUs += _clock.elapsedMicroseconds - started;
    }
  }

  void _frame() {
    if (_closed) return;
    final started = _clock.elapsedMicroseconds;
    final dispatcher = ui.PlatformDispatcher.instance;
    final number = dispatcher.frameData.frameNumber;
    if (_finishing) {
      if (_controlFrames.isEmpty || _controlFrames.last != number) {
        _controlFrames.add(number);
      }
      return;
    }
    if (!_recording) return;
    if (number == _lastFrame) return;
    _lastFrame = number;
    _registrations.add((
      frameNumber: number,
      refreshRateHz: dispatcher.views.first.display.refreshRate,
    ));
    _observerUs += _clock.elapsedMicroseconds - started;
  }

  void _onTimings(List<ui.FrameTiming> frames) {
    if (_closed) return;
    for (final frame in frames) {
      _timings.add((
        frameNumber: frame.frameNumber,
        buildUs: frame.buildDuration.inMicroseconds,
        rasterUs: frame.rasterDuration.inMicroseconds,
      ));
      _timedNumbers.add(frame.frameNumber);
    }
  }

  void _onPointer(PointerEvent event) {
    if (_closed) return;
    if (event is PointerAddedEvent ||
        event is PointerRemovedEvent ||
        event is PointerHoverEvent) {
      return;
    }
    if (_finishing) {
      unawaited(
        _fail(
          StateError('Unexpected input during timing drain'),
          StackTrace.current,
        ),
      );
      return;
    }
    try {
      if (event.kind != PointerDeviceKind.touch) {
        throw StateError('Reading scene requires native touch');
      }
      if (event is PointerDownEvent) {
        if (_pointer != null || _busy) {
          throw StateError('Overlapping reading gesture');
        }
        _pointer = event.pointer;
        _sceneStartUs ??= _clock.elapsedMicroseconds;
        _recording = true;
      }
      _pointerEvents.add({
        'type': event.runtimeType.toString(),
        'pointer': event.pointer,
        'atUs': _clock.elapsedMicroseconds,
        'x': event.position.dx,
        'y': event.position.dy,
      });
      if (event is PointerCancelEvent) {
        throw StateError('Reading gesture cancelled');
      }
      if (event is PointerUpEvent) {
        if (_pointer != event.pointer) {
          throw StateError('Unmatched reading pointer');
        }
        _pointer = null;
        _busy = true;
        _settling = Timer(const Duration(milliseconds: _settleMs), () {
          unawaited(
            _settle().catchError((Object e, StackTrace s) => _fail(e, s)),
          );
        });
      }
    } catch (error, stack) {
      unawaited(_fail(error, stack));
    }
  }

  Future<void> _settle() async {
    final limit = _clock.elapsedMilliseconds + _positionMs;
    Map<String, Object?>? state;
    while (!_closed && _clock.elapsedMilliseconds < limit) {
      state = await _state(readingPhase: true);
      if (state != null && _identity(state) != _identity(_previous!)) break;
      state = null;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    if (_closed) return;
    if (state == null) {
      throw StateError('Native turn did not persist a new readable position');
    }
    _gestures.add({
      'before': _previous,
      'after': state,
      'atUs': _clock.elapsedMicroseconds,
    });
    _previous = state;
    _busy = false;
    _write('reading-state.json', {
      'completedGestures': _gestures.length,
      'state': state,
    });
    if (_gestures.length == expectedGestures) await _finish();
  }

  void _detach() {
    if (_closed) return;
    _closed = true;
    _recording = false;
    _deadline?.cancel();
    _rssTimer?.cancel();
    _settling?.cancel();
    if (identical(_ReadingFrameHost.instance.active, this)) {
      _ReadingFrameHost.instance.active = null;
    }
    if (_attached) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
      _attached = false;
    }
  }

  Future<void> _fail(Object error, StackTrace stack) async {
    if (_completed.isCompleted) return;
    _detach();
    _write('reading-report.json', {
      'measurementAccepted': false,
      'failure': '$error',
      'stack': '$stack',
      'completedGestures': _gestures.length,
      'lastStateDiagnostic': _lastStateDiagnostic,
      'readingStartUs': _sceneStartUs,
      'failureAtUs': _clock.elapsedMicroseconds,
      'gestures': _gestures,
      'pointerEvents': _pointerEvents,
      'timings': [
        for (final t in _timings)
          {
            'frameNumber': t.frameNumber,
            'buildUs': t.buildUs,
            'rasterUs': t.rasterUs,
          },
      ],
      'registrations': [
        for (final r in _registrations)
          {'frameNumber': r.frameNumber, 'refreshRateHz': r.refreshRateHz},
      ],
      'frameworkErrors': context.errors,
    });
    if (!_completed.isCompleted) _completed.complete();
  }

  Future<void> _finish() async {
    _recording = false;
    _finishing = true;
    _deadline?.cancel();
    final readingEndUs = _clock.elapsedMicroseconds;
    // 场景已静止且全部实际位置已保存；收尾帧只排空引擎回调，独立列出，不计阅读分布。
    SchedulerBinding.instance.scheduleFrame();
    // 等待已登记帧的真实timings，不延长场景或移除迟到帧。
    final limit = _clock.elapsedMilliseconds + 2000;
    while (!_closed &&
        (_controlFrames.isEmpty ||
            _registrations.any(
              (r) => !_timedNumbers.contains(r.frameNumber),
            )) &&
        _clock.elapsedMilliseconds < limit) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    if (_closed) return;
    if (_controlFrames.isEmpty) {
      throw StateError('Timing control frame was not drawn');
    }
    if (_registrations.length < 120) {
      throw StateError('Insufficient actual reading frames');
    }
    final metrics = calculateEpubReadingFrameMetrics(
      registrations: _registrations,
      timings: _timings,
    );
    final duration = readingEndUs - _sceneStartUs!;
    final registeredNumbers = _registrations.map((r) => r.frameNumber).toSet();
    _detach();
    final sourceUnchanged =
        (await sha256.bind(context.source.openRead()).first).toString() ==
        context.sourceDigest;
    final hardwareAfter = await _hardware();
    _write('reading-report.json', {
      'measurementAccepted': context.errors.isEmpty && sourceUnchanged,
      'failure': context.errors.isEmpty && sourceUnchanged
          ? null
          : 'Framework or source validation failed',
      'scene':
          '$expectedGestures native reading gestures; each persists a distinct raster-proven position',
      'expectedGestures': expectedGestures,
      'completedGestures': _gestures.length,
      'durationUs': duration,
      'readingStartUs': _sceneStartUs,
      'readingEndUs': readingEndUs,
      'metrics': metrics,
      'gestures': _gestures,
      'pointerEvents': _pointerEvents,
      'frames': [
        for (final t in _timings)
          if (registeredNumbers.contains(t.frameNumber))
            {
              'frameNumber': t.frameNumber,
              'buildUs': t.buildUs,
              'rasterUs': t.rasterUs,
            },
      ],
      'registrations': [
        for (final r in _registrations)
          {'frameNumber': r.frameNumber, 'refreshRateHz': r.refreshRateHz},
      ],
      'rssSamples': _rss,
      'frameObserverWorkUs': _observerUs,
      'stateObservationElapsedUs': _stateObserverUs,
      'controlFrameRequests': 1,
      'controlFrameNumbers': _controlFrames,
      'controlFrameTimings': [
        for (final t in _timings)
          if (_controlFrames.contains(t.frameNumber))
            {
              'frameNumber': t.frameNumber,
              'buildUs': t.buildUs,
              'rasterUs': t.rasterUs,
            },
      ],
      'sourceUnchanged': sourceUnchanged,
      'hardwareBefore': _hardwareBefore,
      'hardwareAfter': hardwareAfter,
      'processMaxRssBytes': ProcessInfo.maxRss,
      'receivedTimingCount': _timings.length,
      'otherFrameTimings': [
        for (final t in _timings)
          if (!registeredNumbers.contains(t.frameNumber) &&
              !_controlFrames.contains(t.frameNumber))
            {
              'frameNumber': t.frameNumber,
              'buildUs': t.buildUs,
              'rasterUs': t.rasterUs,
            },
      ],
      'frameworkErrors': context.errors,
    });
    _completed.complete();
  }

  Future<void> run() async {
    _clock.start();
    try {
      if (expectedGestures != 30 &&
          !(expectedGestures == 90 &&
              context.publicationId == 'epub-open-images-paged')) {
        throw ArgumentError.value(expectedGestures, 'expectedGestures');
      }
      _hardwareBefore = await _hardware();
      final limit = _clock.elapsedMilliseconds + _initialMs;
      while (_clock.elapsedMilliseconds < limit) {
        _previous = await _state(readingPhase: false);
        if (_previous != null) break;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      if (_previous == null) {
        throw StateError('Initial readable state unavailable');
      }
      if (expectedGestures == 90 && _previous!['mode'] != 'paged') {
        throw StateError('The 90-input pressure scene requires paged mode');
      }
      _ReadingFrameHost.instance.attach(this);
      SchedulerBinding.instance.addTimingsCallback(_onTimings);
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
      _attached = true;
      _rssTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        _rss.add({
          'atUs': _clock.elapsedMicroseconds,
          'bytes': ProcessInfo.currentRss,
        });
      });
      _deadline = Timer(const Duration(milliseconds: _sceneMs), () {
        unawaited(
          _fail(
            StateError('Native reading scene deadline exceeded'),
            StackTrace.current,
          ),
        );
      });
      _write('reading-ready.json', {
        'expectedGestures': expectedGestures,
        'state': _previous,
      });
    } catch (error, stack) {
      await _fail(error, stack);
    }
    await _completed.future;
  }
}
