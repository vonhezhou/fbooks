import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:logging/logging.dart';
import 'package:pdfrx/pdfrx.dart';

double pdfSelectionEdgeVelocity(double position, double extent) {
  if (extent <= 0) return 0;
  final band = math.min(48.0, extent / 3);
  if (position < band) return -320 * ((band - position) / band).clamp(0, 1);
  if (position > extent - band) {
    return 320 * ((position - extent + band) / band).clamp(0, 1);
  }
  return 0;
}

PdfTextSelectionPoint? pdfSelectionPointAt(PdfPageText text, PdfPoint point) {
  var distance = double.infinity;
  int? closest;
  for (var i = 0; i < text.charRects.length; i++) {
    final rect = text.charRects[i];
    if (rect.containsPoint(point)) return PdfTextSelectionPoint(text, i);
    final candidate = rect.distanceSquaredTo(point);
    if (candidate < distance) {
      distance = candidate;
      closest = i;
    }
  }
  return closest != null && distance <= 64
      ? PdfTextSelectionPoint(text, closest)
      : null;
}

class PdfSelectionEdgeScroll {
  PdfSelectionEdgeScroll(
    this.viewer, {
    this.elapsed,
    Future<PdfPageText> Function(PdfPage)? loadText,
  }) : _loadText = loadText ?? _loadNativeText;

  static Future<PdfPageText> _loadNativeText(PdfPage page) =>
      page.loadStructuredText();

  final PdfViewerController viewer;
  final Duration Function()? elapsed;
  final Future<PdfPageText> Function(PdfPage) _loadText;
  final _clock = Stopwatch();
  final _text = <int, PdfPageText>{};
  Timer? _timer;
  Offset? _pointer;
  Offset? _gripOffset;
  PdfTextSelectionPoint? _fixed;
  PdfTextSelectionRange? _lastRange;
  bool _horizontal = false;
  bool _scrolled = false;
  bool _busy = false;
  int _generation = 0;
  int _previousTick = 0;

  void pointer(PointerEvent event) {
    if (event is PointerDownEvent && _fixed != null) {
      // 第二根手指交给缩放手势，不能继续沿第一根手指的固定端滚动。
      end();
      return;
    }
    _pointer = event.position;
    if (event is PointerCancelEvent) {
      end();
    } else if (event is PointerUpEvent) {
      // SDK 的 panEnd 随后才执行；先停时钟，保留最后范围供它恢复。
      _timer?.cancel();
      _timer = null;
    } else {
      _ensureTimer();
    }
  }

  void start(PdfTextSelectionAnchor anchor, {required bool horizontal}) {
    end();
    final range = viewer.textSelectionDelegate.textSelectionPointRange;
    final point = viewer.documentToGlobal(anchor.anchorPoint);
    if (range == null || point == null || _pointer == null) return;
    _horizontal = horizontal;
    _gripOffset = _pointer! - point;
    _fixed = anchor.type == PdfTextSelectionAnchorType.a
        ? range.end
        : range.start;
    _text[anchor.page.pageNumber] = anchor.page;
    _lastRange = range;
    _ensureTimer();
  }

  void update() {
    _ensureTimer();
    if (_scrolled && !_busy) unawaited(_updateRange(_generation));
  }

  void end() {
    _timer?.cancel();
    _timer = null;
    _generation++;
    if (_scrolled && _lastRange != null && viewer.isReady) {
      // SDK 松手时仍按拖动前的变换偏移计算；保持本轮实际命中的规范范围。
      unawaited(
        viewer.textSelectionDelegate.setTextSelectionPointRange(_lastRange!),
      );
    }
    _gripOffset = null;
    _fixed = null;
    _lastRange = null;
    _scrolled = false;
    _busy = false;
    _text.clear();
    _clock.stop();
  }

  Offset _velocity() {
    final pointer = _pointer;
    if (pointer == null || !viewer.isReady) return Offset.zero;
    final local = viewer.globalToLocal(pointer);
    if (local == null) return Offset.zero;
    return _horizontal
        ? Offset(pdfSelectionEdgeVelocity(local.dx, viewer.viewSize.width), 0)
        : Offset(0, pdfSelectionEdgeVelocity(local.dy, viewer.viewSize.height));
  }

  void _ensureTimer() {
    if (_fixed == null || _timer != null || _velocity() == Offset.zero) return;
    _clock
      ..reset()
      ..start();
    _previousTick = (elapsed?.call() ?? _clock.elapsed).inMilliseconds;
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (_busy || !viewer.isReady) return;
      final velocity = _velocity();
      if (velocity == Offset.zero) {
        _timer?.cancel();
        _timer = null;
        return;
      }
      final now = (elapsed?.call() ?? _clock.elapsed).inMilliseconds;
      final elapsedSeconds = (now - _previousTick).clamp(0, 48) / 1000;
      _previousTick = now;
      final previous = viewer.value;
      viewer.value = Matrix4.copy(previous)
        ..translateByDouble(
          -velocity.dx * elapsedSeconds / viewer.currentZoom,
          -velocity.dy * elapsedSeconds / viewer.currentZoom,
          0,
          1,
        );
      if (viewer.value == previous) return;
      _scrolled = true;
      unawaited(_updateRange(_generation));
    });
  }

  Future<void> _updateRange(int generation) async {
    if (_fixed == null || _gripOffset == null || _pointer == null) return;
    _busy = true;
    try {
      final document = viewer.document;
      while (generation == _generation && viewer.isReady) {
        final point = viewer.globalToDocument(_pointer! - _gripOffset!);
        if (point == null) return;
        final layouts = viewer.layout.pageLayouts;
        final i = layouts.indexWhere((rect) => rect.contains(point));
        if (i < 0) return;
        final rect = layouts[i];
        final page = document.pages[i];
        final text = _text[i + 1] ?? await _loadText(page);
        if (generation != _generation || !viewer.isReady) return;
        _text[i + 1] = text;
        // 取字期间指针可能已离开本页，按最新指针重新命中，不能写回旧位置。
        if (viewer.globalToDocument(_pointer! - _gripOffset!) != point) {
          continue;
        }
        final location = point
            .translate(-rect.left, -rect.top)
            .toPdfPoint(page: page, scaledPageSize: rect.size);
        final moving = pdfSelectionPointAt(text, location);
        if (moving == null) return;
        final range = PdfTextSelectionRange.fromPoints(_fixed!, moving);
        _lastRange = range;
        await viewer.textSelectionDelegate.setTextSelectionPointRange(range);
        return;
      }
    } catch (error, stack) {
      if (generation == _generation) {
        end();
        Logger('PdfSelectionEdgeScroll')
            .warning('PDF selection scrolling failed', error, stack);
      }
    } finally {
      if (generation == _generation) _busy = false;
    }
  }
}
