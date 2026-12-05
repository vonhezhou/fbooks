import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/features/reader/presentation/comic_reader_page.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_painter.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_shader_painter.dart';
import 'package:fbooks/main.dart' as app;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'epub_reading_performance_metrics.dart';

// 观察正式入口，不注入翻页回调、位置或计时；仅独立 Profile 宿主可启用。
void main(List<String> arguments) {
  if (!kProfileMode ||
      !const bool.fromEnvironment('FBOOKS_COMIC_FRAME_PROBE')) {
    throw StateError('Use the dedicated comic frame Profile host');
  }
  app.main(arguments);
  _ComicFrameProbe().install();
}

class _ComicFrameProbe {
  static const _channel = MethodChannel('fbooks.acceptance/comicFrames');
  static const _bundle =
      'com.github.vonhezhou.fbooks.comicPhysicalAcceptance20261201';
  final _registrations = <EpubReadingFrameRegistration>[];
  final _timings = <EpubReadingFrameTiming>[];
  final _pointers = <Map<String, Object?>>[];
  final _errors = <String>[];
  final _clock = Stopwatch();
  bool _started = false, _recording = false, _draining = false;
  int _observerUs = 0;
  String? _observedPainter, _renderer, _publication;
  Map<String, Object?>? _hardwareBefore;
  FlutterExceptionHandler? _previousErrorHandler;

  void install() {
    SchedulerBinding.instance.addPersistentFrameCallback((_) => _frame());
    registerExtension('ext.fbooks.comicFrames', (_, parameters) async {
      try {
        final hardware = await _channel.invokeMapMethod<String, Object?>(
          'state',
        );
        if (hardware?['bundle'] != _bundle) {
          throw StateError('Independent host identity required');
        }
        final result = switch (parameters['command']) {
          'state' => await _state(),
          'start' => await _start(parameters, hardware!),
          'stop' => await _stop(hardware!),
          _ => throw ArgumentError('Unknown observation command'),
        };
        return ServiceExtensionResponse.result(jsonEncode(result));
      } catch (error, stack) {
        return ServiceExtensionResponse.error(
          ServiceExtensionResponse.extensionError,
          '$error\n$stack',
        );
      }
    });
  }

  List<Element> _readers() {
    final readers = <Element>[];
    void visit(Element element) {
      final widget = element.widget;
      if (widget is Offstage && widget.offstage) return;
      if (widget is ComicReaderPage) readers.add(element);
      element.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    return readers;
  }

  Future<Map<String, Object?>> _state() async {
    final readers = _readers();
    if (readers.length != 1) {
      throw StateError('Exactly one comic reader required');
    }
    final reader = readers.single;
    final id = (reader.widget as ComicReaderPage).publicationId;
    final container = ProviderScope.containerOf(reader, listen: false);
    final progress = await container
        .read(readingProgressRepositoryProvider)
        .load(id);
    final encoded = progress == null
        ? null
        : ReadingLocatorCodec.encode(progress.locator);
    return {
      'pid': pid,
      'publicationId': id,
      'renderer': container
          .read(readerDisplayPreferencesProvider)
          .requireValue
          .pageCurlRenderer
          .name,
      'locator': encoded == null
          ? null
          : {'type': encoded.type, 'value': jsonDecode(encoded.value)},
      'recording': _recording,
    };
  }

  Future<Map<String, Object?>> _start(
    Map<String, String> parameters,
    Map<String, Object?> hardware,
  ) async {
    if (_started) throw StateError('Use a new process for each measured scene');
    if (hardware['thermalState'] != 0 ||
        hardware['lowPowerMode'] != false ||
        hardware['applicationState'] != 0) {
      throw StateError('Nominal, foreground hardware state required');
    }
    final state = await _state();
    final renderer = parameters['renderer'];
    if (!const ['mesh', 'shader'].contains(renderer) ||
        renderer != state['renderer'] ||
        parameters['publicationId'] != state['publicationId']) {
      throw StateError('Scene identity or renderer mismatch');
    }
    _publication = state['publicationId']! as String;
    _renderer = renderer;
    _hardwareBefore = hardware;
    _previousErrorHandler = FlutterError.onError;
    FlutterError.onError = _error;
    SchedulerBinding.instance.addTimingsCallback(_timed);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
    _started = _recording = true;
    _clock.start();
    return {'ready': true, 'state': state, 'hardware': hardware};
  }

  void _error(FlutterErrorDetails details) {
    _errors.add(details.exceptionAsString());
    _previousErrorHandler?.call(details);
  }

  void _frame() {
    if (!_recording) return;
    final started = _clock.elapsedMicroseconds;
    final dispatcher = ui.PlatformDispatcher.instance;
    final frame = dispatcher.frameData.frameNumber;
    if (_registrations.isEmpty || _registrations.last.frameNumber != frame) {
      _registrations.add((
        frameNumber: frame,
        refreshRateHz: dispatcher.views.first.display.refreshRate,
      ));
    }
    // 只在首次实际卷页面出现前观察；计入观察开销，不从帧耗时扣减。
    if (_observedPainter == null) {
      void visit(Element element) {
        if (_observedPainter != null) return;
        final widget = element.widget;
        if (widget is Offstage && widget.offstage) return;
        if (widget is CustomPaint) {
          if (widget.painter is CurlShaderPainter) _observedPainter = 'shader';
          if (widget.painter is CurlPainter) _observedPainter = 'mesh';
        }
        element.visitChildren(visit);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(visit);
    }
    _observerUs += _clock.elapsedMicroseconds - started;
  }

  void _timed(List<ui.FrameTiming> frames) {
    for (final frame in frames) {
      _timings.add((
        frameNumber: frame.frameNumber,
        buildUs: frame.buildDuration.inMicroseconds,
        rasterUs: frame.rasterDuration.inMicroseconds,
      ));
    }
  }

  void _pointer(PointerEvent event) {
    if (event is PointerAddedEvent || event is PointerRemovedEvent) return;
    if (_draining) _errors.add('Input during timing drain');
    _pointers.add({
      'type': event.runtimeType.toString(),
      'pointer': event.pointer,
      'kind': event.kind.name,
      'sourceUs': event.timeStamp.inMicroseconds,
      'x': event.position.dx,
      'y': event.position.dy,
    });
  }

  Future<Map<String, Object?>> _stop(Map<String, Object?> hardware) async {
    if (!_recording) throw StateError('No active scene');
    _recording = false;
    _draining = true;
    final sceneUs = _clock.elapsedMicroseconds;
    // 排空批量晚到的 timings；控制帧不在阅读登记集合内。
    SchedulerBinding.instance.scheduleFrame();
    final deadline = _clock.elapsedMilliseconds + 2000;
    while (_clock.elapsedMilliseconds < deadline) {
      final numbers = _timings.map((t) => t.frameNumber).toSet();
      if (_registrations.every((r) => numbers.contains(r.frameNumber))) break;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    SchedulerBinding.instance.removeTimingsCallback(_timed);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    FlutterError.onError = _previousErrorHandler;
    _draining = false;
    Map<String, Object?> state;
    try {
      state = await _state();
    } catch (error) {
      state = {'error': '$error'};
      _errors.add('Final state unavailable: $error');
    }
    Map<String, Object>? metrics;
    try {
      metrics = calculateEpubReadingFrameMetrics(
        registrations: _registrations,
        timings: _timings,
      );
    } catch (error) {
      _errors.add('Frame correspondence rejected: $error');
    }
    final downs = _pointers
        .where((p) => p['type'] == 'PointerDownEvent')
        .length;
    final ups = _pointers.where((p) => p['type'] == 'PointerUpEvent').length;
    final cancels = _pointers
        .where((p) => p['type'] == 'PointerCancelEvent')
        .length;
    final valid =
        downs == 30 &&
        ups == 30 &&
        cancels == 0 &&
        _errors.isEmpty &&
        _hardwareBefore?['thermalState'] == 0 &&
        hardware['thermalState'] == 0 &&
        hardware['lowPowerMode'] == false &&
        hardware['applicationState'] == 0 &&
        _registrations.length >= 30 &&
        _observedPainter == _renderer &&
        state['publicationId'] == _publication;
    return {
      'sceneValid': valid,
      'state': state,
      'sceneUs': sceneUs,
      'observerUs': _observerUs,
      'observedPainter': _observedPainter,
      'hardwareBefore': _hardwareBefore,
      'hardwareAfter': hardware,
      'pointerDownCount': downs,
      'pointerUpCount': ups,
      'pointerCancelCount': cancels,
      'errors': _errors,
      'metrics': metrics,
      'registrations': [
        for (final f in _registrations)
          {'frame': f.frameNumber, 'refreshRateHz': f.refreshRateHz},
      ],
      'timings': [
        for (final f in _timings)
          {
            'frame': f.frameNumber,
            'buildUs': f.buildUs,
            'rasterUs': f.rasterUs,
          },
      ],
      'pointers': _pointers,
    };
  }
}
