import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'epub_open_performance_metrics.dart';
import 'epub_open_readable_frame.dart';

/// 一个 UI isolate 仅装配一个轻量帧回调，不随反复开书累计闭包和正文引用。
class _FrameHost {
  static final instance = _FrameHost();
  EpubOpenPerformanceRecorder? active;
  bool installed = false;
  void attach(EpubOpenPerformanceRecorder recorder) {
    if (active != null) throw StateError('Concurrent performance recorder');
    active = recorder;
    if (installed) return;
    installed = true;
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      final recorder = active;
      if (recorder == null) return;
      final number = ui.PlatformDispatcher.instance.frameData.frameNumber;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (identical(active, recorder)) recorder._observe(number);
      });
    });
  }
}

/// 隔离探针使用的原始量具；不更改阅读器、路由或缓存行为。
class EpubOpenPerformanceRecorder {
  EpubOpenPerformanceRecorder({
    required this.publicationId,
    required this.expectedSource,
    required this.readerWorkStarts,
    required this.root,
    required this.hasReadingSession,
    this.maxClockResidualUs = 1000,
  });
  final String publicationId;
  final TextRange expectedSource;
  final int Function() readerWorkStarts;
  final Element? Function() root;
  final bool Function() hasReadingSession;
  final int maxClockResidualUs;
  final _clock = Stopwatch();
  final _completed = Completer<EpubOpenMetrics>();
  final _clocks = <EpubFrameClockSample>[];
  final _observations = <EpubReadableFrame>[];
  final _frames = <EpubRasterFrame>[];
  final _rss = <({int atUs, int bytes})>[];
  final _observerCosts = <int>[];
  final _renderSettings = <int, Map<String, Object?>>{};
  int _initialWorkStarts = 0;
  int _calibrationFrames = 0;
  bool _started = false;
  bool _closed = false;
  bool _interactiveSeen = false;
  EpubOpenTap? _tap;
  EpubOpenMetrics? _result;
  Object? _failure;
  Timer? _sampling;

  Future<EpubOpenMetrics> get completed => _completed.future;
  int get monotonicUs => _clock.elapsedMicroseconds;
  bool get clockPrepared => _clocks.length >= 2 && _failure == null;
  Object? get failure => _failure;

  void start() {
    if (_started) throw StateError('Recorder already started');
    _started = true;
    _clock.start();
    _initialWorkStarts = readerWorkStarts();
    _FrameHost.instance.attach(this);
    SchedulerBinding.instance.addTimingsCallback(_timings);
    _sampleRss();
    _sampling = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _sampleRss(),
    );
  }

  /// 调用方在封面祖先 Listener 的 up 入口记录，先于 onTap 识别器启动阅读。
  void acceptCoverTap({
    required int atUs,
    required int pointer,
    required String kind,
  }) {
    if (!_started || _closed || _tap != null) {
      throw StateError('Invalid cover tap lifecycle');
    }
    _tap = (
      monotonicUs: atUs,
      pointer: pointer,
      kind: kind,
      acceptedCoverTap: true,
      readerWorkStartsSinceArm: readerWorkStarts() - _initialWorkStarts,
    );
    _sampleRss();
    _tryComplete();
  }

  void _sampleRss() {
    if (_closed || _result != null || _failure != null) return;
    _rss.add((atUs: monotonicUs, bytes: ProcessInfo.currentRss));
    if (_tap == null && _rss.length > 20) _rss.removeAt(0);
  }

  void _observe(int frameNumber) {
    if (_closed ||
        _tap == null ||
        _result != null ||
        _failure != null ||
        _interactiveSeen ||
        !hasReadingSession()) {
      return;
    }
    final element = root();
    if (element == null) return;
    final started = monotonicUs;
    try {
      Map<String, Object?>? settings;
      final proof = observeEpubReadableFrame(
        requireRasterImages: const bool.fromEnvironment(
          'FBOOKS_OPEN_REQUIRE_RASTER_IMAGES',
        ),
        root: element,
        publicationId: publicationId,
        expectedSource: expectedSource,
        frameNumber: frameNumber,
        observedMonotonicUs: started,
        onReadableSettings: (value) => settings = value,
      );
      if (proof != null) {
        if (_observations.isEmpty) {
          _observations.add(proof);
          if (settings != null) _renderSettings[proof.frameNumber] = settings!;
        }
        if (proof.selectionRegistered && proof.navigationReady) {
          if (_observations.last.frameNumber != proof.frameNumber) {
            _observations.add(proof);
            if (settings != null) {
              _renderSettings[proof.frameNumber] = settings!;
            }
          }
          _interactiveSeen = true;
        }
      }
    } catch (error, stack) {
      _fail(error, stack);
    } finally {
      _observerCosts.add(monotonicUs - started);
    }
    _tryComplete();
  }

  void _timings(List<ui.FrameTiming> frames) {
    if (_closed || _result != null || _failure != null) return;
    final before = monotonicUs;
    final wall = DateTime.now().microsecondsSinceEpoch;
    final after = monotonicUs;
    try {
      for (final frame in frames) {
        _clocks.add(
          correlateEpubRasterClock(
            engineRasterFinishUs: frame.timestampInMicroseconds(
              ui.FramePhase.rasterFinish,
            ),
            rasterFinishWallUs: frame.timestampInMicroseconds(
              ui.FramePhase.rasterFinishWallTime,
            ),
            sampleWallUs: wall,
            sampleMonotonicBeforeUs: before,
            sampleMonotonicAfterUs: after,
          ),
        );
        if (_tap != null) {
          _frames.add((
            frameNumber: frame.frameNumber,
            engineFrameStartUs: frame.timestampInMicroseconds(
              ui.FramePhase.buildStart,
            ),
            buildFinishUs: frame.timestampInMicroseconds(
              ui.FramePhase.buildFinish,
            ),
            rasterStartUs: frame.timestampInMicroseconds(
              ui.FramePhase.rasterStart,
            ),
            rasterFinishUs: frame.timestampInMicroseconds(
              ui.FramePhase.rasterFinish,
            ),
          ));
        }
      }
      if (_tap == null) {
        if (_clocks.length > 64) _clocks.removeRange(0, _clocks.length - 64);
        if (_clocks.length < 2) {
          _calibrationFrames++;
          SchedulerBinding.instance.scheduleFrame();
        }
      }
    } catch (error, stack) {
      _fail(error, stack);
    }
    _tryComplete();
  }

  void _tryComplete() {
    final tap = _tap;
    if (tap == null || _result != null || _failure != null || _closed) return;
    try {
      final result = evaluateEpubOpenMetrics(
        publicationId: publicationId,
        expectedSource: expectedSource,
        tap: tap,
        clocks: _clocks,
        observations: _observations,
        rasterFrames: _frames,
        maxClockResidualUs: maxClockResidualUs,
      );
      if (result.openToInteractiveUs == null) return;
      _result = result;
      _sampling?.cancel();
      _completed.complete(result);
    } on EpubOpenMeasurementRejected catch (error, stack) {
      if ({
        EpubOpenMeasurementFailure.notReadable,
        EpubOpenMeasurementFailure.missingClock,
        EpubOpenMeasurementFailure.missingRasterFrame,
      }.contains(error.reason)) {
        return;
      }
      _fail(error, stack);
    } catch (error, stack) {
      _fail(error, stack);
    }
  }

  void _fail(Object error, StackTrace stack) {
    if (_failure != null || _result != null) return;
    _failure = error;
    _sampling?.cancel();
    if (!_completed.isCompleted) _completed.completeError(error, stack);
  }

  Map<String, Object?> report() {
    final tap = _tap;
    final result = _result;
    final window = tap == null || result == null
        ? <({int atUs, int bytes})>[]
        : _rss
              .where(
                (sample) =>
                    sample.atUs >= tap.monotonicUs &&
                    sample.atUs <= tap.monotonicUs + result.openToReadableUs,
              )
              .toList();
    return {
      'rasterImageReadinessRequired': const bool.fromEnvironment(
        'FBOOKS_OPEN_REQUIRE_RASTER_IMAGES',
      ),
      'measurementAccepted': result != null,
      'failure': _failure?.toString(),
      'tap': tap == null
          ? null
          : {
              'atUs': tap.monotonicUs,
              'pointer': tap.pointer,
              'kind': tap.kind,
              'readerWorkStartsSinceArm': tap.readerWorkStartsSinceArm,
            },
      'openToReadableUs': result?.openToReadableUs,
      'openToInteractiveObservedUs': result?.openToInteractiveUs,
      'clockResidualUs': result?.clockResidualUs,
      'maxClockResidualUs': maxClockResidualUs,
      'calibrationFramesRequested': _calibrationFrames,
      'clocks': [
        for (final clock in _clocks)
          {
            'engineUs': clock.engineUs,
            'monotonicUs': clock.monotonicUs,
            'uncertaintyUs': clock.uncertaintyUs,
          },
      ],
      'readyFrames': [
        for (final frame in _observations)
          {
            'frameNumber': frame.frameNumber,
            'observedMonotonicUs': frame.observedMonotonicUs,
            'sourceKey': frame.visibleSourceRange.chapterKey,
            'sourceRevision': frame.visibleSourceRange.revision,
            'sourceStart': frame.visibleSourceRange.start,
            'sourceEnd': frame.visibleSourceRange.end,
            'registered': frame.selectionRegistered,
            'navigationReady': frame.navigationReady,
          },
      ],
      'rasterFrames': [
        for (final frame in _frames)
          {
            'frameNumber': frame.frameNumber,
            'buildStartUs': frame.engineFrameStartUs,
            'buildFinishUs': frame.buildFinishUs,
            'rasterStartUs': frame.rasterStartUs,
            'rasterFinishUs': frame.rasterFinishUs,
          },
      ],
      'observerWorkUs': _observerCosts,
      'renderSettingsByFrame': {
        for (final entry in _renderSettings.entries)
          '${entry.key}': entry.value,
      },
      'rssSamplingIntervalUs': 50000,
      'rssSamples': [
        for (final sample in _rss) {'atUs': sample.atUs, 'bytes': sample.bytes},
      ],
      'openSampledRssPeakBytes': window.isEmpty
          ? null
          : window.map((s) => s.bytes).reduce((a, b) => a > b ? a : b),
      'openRssSampleCount': window.length,
      'processMaxRssBytes': ProcessInfo.maxRss,
      'excludes': 'Hardware input queue before Dart dispatch, compositor presentation and display scanout. Sampled RSS is a lower bound and includes probe/runtime allocations.',
    };
  }

  void dispose() {
    if (_closed) return;
    _closed = true;
    _sampling?.cancel();
    SchedulerBinding.instance.removeTimingsCallback(_timings);
    if (identical(_FrameHost.instance.active, this)) {
      _FrameHost.instance.active = null;
    }
    _clocks.clear();
    _frames.clear();
    _observations.clear();
    _rss.clear();
    _observerCosts.clear();
    _renderSettings.clear();
  }
}
