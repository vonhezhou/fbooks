import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_shader_painter.dart';

import 'package:fbooks/features/reader/presentation/page_curl/curl_drag.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_motion.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_painter.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// 一个手势持有单页／双页卷曲贴图及可选落页图，取消和卸载时统一释放。
class CurlTurnPages {
  CurlTurnPages({
    required ui.Image current,
    required ui.Image target,
    this.onCommit,
    this.paperBounds,
    this.landingImage,
  }) : images = [current, target],
       spread = false;
  CurlTurnPages.spread(
    List<ui.Image> faces, {
    this.onCommit,
    this.paperBounds,
    this.landingImage,
  }) : images = List.unmodifiable(faces),
       spread = true {
    if (images.length != 4) throw ArgumentError('A spread requires four faces');
  }
  final List<ui.Image> images;
  final bool spread;
  final VoidCallback? onCommit;
  final Rect? paperBounds;
  // 与卷曲贴图一起持有，取消时释放，提交时通过 clone 交接给静止页。
  final ui.Image? landingImage;
  ui.Image get current => images[0];
  ui.Image get target => images[1];

  void dispose() {
    for (final image in images) {
      image.dispose();
    }
    landingImage?.dispose();
  }
}

class PageCurlController {
  _PageCurlViewportState? _state;
  Future<void> turn(int direction) async => _state?._turn(direction);
}

class PageCurlViewport extends StatefulWidget {
  const PageCurlViewport({
    super.key,
    required this.revision,
    required this.paperColor,
    required this.prepareTurn,
    required this.onTurn,
    required this.child,
    this.enabled = true,
    this.rtl = false,
    this.rawDrag = false,
    this.allowDiagonalStart = false,
    this.reserveSelectionModifier = false,
    this.slide = false,
    this.renderer = PageCurlRenderer.mesh,
    this.controller,
  });

  final Object revision;
  final bool enabled;
  final bool rtl, rawDrag;
  final bool allowDiagonalStart;
  final bool reserveSelectionModifier;
  final bool slide;
  final PageCurlRenderer renderer;
  final PageCurlController? controller;
  final Color paperColor;
  final Future<CurlTurnPages?> Function(int direction) prepareTurn;
  final ValueChanged<int> onTurn;
  final Widget child;

  @override
  State<PageCurlViewport> createState() => _PageCurlViewportState();
}

class _PageCurlViewportState extends State<PageCurlViewport>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _animation = AnimationController.unbounded(vsync: this)
    ..addListener(_tick);
  final _tracker = CurlMotionTracker();
  final _mesh = CurlMesh();
  ui.FragmentShader? _shader;
  int _shaderRequest = 0;
  final _rawPointers = <int>{};
  VelocityTracker? _rawVelocity;
  bool _activeRaw = false;
  Rect get _paperBounds => _pages?.paperBounds ?? Offset.zero & _size;
  Size get _paperSize => Size(
    _paperBounds.width / (_pages?.spread == true && !widget.slide ? 2 : 1),
    _paperBounds.height,
  );
  double get _logicalDelta => (_point.dx - _origin.dx) * (widget.rtl ? -1 : 1);
  CurlTurnPages? _pages;
  CurlReleaseMotion? _release;
  CurlDragPose? _pose, _takeover;
  Offset _origin = Offset.zero, _point = Offset.zero;
  Size _size = Size.zero;
  Duration? _stamp, _lastMoveStamp;
  int _direction = 0, _token = 0;
  int? _pointer;
  bool _canceled = false;
  bool _outerDragging = false;
  bool _dragging = false, _loading = false;
  double _slop = kTouchSlop;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller?._state = this;
    _loadShader();
  }

  @override
  void didUpdateWidget(PageCurlViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
    if (oldWidget.renderer != widget.renderer ||
        oldWidget.slide != widget.slide) {
      _loadShader();
    }
    if (oldWidget.revision != widget.revision ||
        oldWidget.enabled != widget.enabled ||
        oldWidget.rtl != widget.rtl ||
        oldWidget.allowDiagonalStart != widget.allowDiagonalStart ||
        oldWidget.slide != widget.slide ||
        oldWidget.renderer != widget.renderer) {
      _reset();
    }
  }

  Future<void> _loadShader() async {
    final request = ++_shaderRequest;
    if (widget.renderer != PageCurlRenderer.shader || widget.slide) return;
    try {
      final program = await ui.FragmentProgram.fromAsset(curlShaderAsset);
      if (!mounted || request != _shaderRequest) return;
      final shader = program.fragmentShader();
      setState(() {
        _shader?.dispose();
        _shader = shader;
      });
    } catch (error, stack) {
      // 加载失败时继续用 Mesh 翻页，切换设置后可重新加载。
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'page curl',
          context: ErrorDescription('loading the page curl shader'),
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      setState(() {
        _rawPointers.clear();
        _activeRaw = false;
        _reset();
      });
    }
  }

  void _reset() {
    _outerDragging = false;
    _token++;
    _animation.stop();
    _release = null;
    _pages?.dispose();
    _pages = null;
    _pose = _takeover = null;
    _direction = 0;
    _dragging = _loading = false;
    _activeRaw = false;
    _tracker.reset();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // 新组件可能已先绑定同一控制器，旧组件只能解除自己的绑定。
    if (widget.controller?._state == this) {
      widget.controller?._state = null;
    }
    _reset();
    _shaderRequest++;
    _shader?.dispose();
    _animation.dispose();
    super.dispose();
  }

  void _tick() {
    if (_release case final motion?) {
      setState(() {
        _pose = motion.poseAt(
          (_animation.lastElapsedDuration ?? Duration.zero).inMicroseconds /
              1000000,
        );
      });
    }
  }

  void _start(DragStartDetails details) {
    if (_loading) return;
    final reserved = MediaQuery.systemGestureInsetsOf(context);
    final globalX = details.globalPosition.dx;
    // 系统边缘属于整个 Flutter 视图，双书窗格会覆写局部 MediaQuery.size。
    final view = View.of(context);
    final viewWidth = view.physicalSize.width / view.devicePixelRatio;
    final leadingLeft = Directionality.of(context) == TextDirection.ltr;
    // iOS 路由返回热区不在 systemGestureInsets 中；与 Cupertino 返回识别器
    // 一样，预留起始侧至少 20 逻辑像素，并覆盖刘海侧的安全区。
    final routeBackWidth = math.max(
      20.0,
      (leadingLeft ? view.padding.left : view.padding.right) /
          view.devicePixelRatio,
    );
    final routeBackEdge =
        Theme.of(context).platform == TargetPlatform.iOS &&
        (ModalRoute.of(context)?.popGestureEnabled ?? false) &&
        (leadingLeft
            ? globalX < routeBackWidth
            : globalX > viewWidth - routeBackWidth);
    if (routeBackEdge ||
        _release == null &&
            (reserved.left > 0 && globalX < reserved.left ||
                reserved.right > 0 && globalX > viewWidth - reserved.right)) {
      _dragging = false;
      return;
    }
    _slop = computeHitSlop(
      details.kind ?? ui.PointerDeviceKind.touch,
      MediaQuery.gestureSettingsOf(context),
    );
    _tracker.reset();
    _stamp = _lastMoveStamp = details.sourceTimeStamp;
    _dragging = true;
    _canceled = false;
    if (_release != null) {
      _takeover = _pose;
      _origin = details.localPosition;
      _token++;
      _animation.stop();
      _release = null;
      _tracker.add(_pose!, details.sourceTimeStamp);
    } else {
      _takeover = null;
    }
    _point = details.localPosition;
  }

  void _update(DragUpdateDetails details) {
    if (!_dragging) return;
    _point = details.localPosition;
    _stamp = _lastMoveStamp = details.sourceTimeStamp;
    if (_direction == 0) {
      final delta = _point - _origin;
      if (delta.distance < _slop) return;
      if (!curlDragHasHorizontalIntent(delta)) {
        if (!widget.allowDiagonalStart || !widget.rawDrag || widget.slide) {
          _dragging = false;
          return;
        }
        // 竖屏页角到对角的自然轨迹在像素上可能纵移更多。按视口比例
        // 判断斜拖，并要求明确横移；尚未满足时继续等待，不永久取消。
        if (delta.dx.abs() < _slop ||
            delta.dx.abs() / _size.width < delta.dy.abs() / _size.height) {
          return;
        }
      }
      _direction = _logicalDelta < 0 ? 1 : -1;
      unawaited(_prepare());
    }
    if (_pages != null) _applyPose();
  }

  Future<void> _turn(int direction) async {
    if (!widget.enabled ||
        _loading ||
        _dragging ||
        _release != null ||
        direction.abs() != 1) {
      return;
    }
    _direction = direction;
    _canceled = false;
    _tracker.reset();
    await _prepare(forcedTarget: direction > 0 ? 1 : 0);
  }

  Future<void> _prepare({double? forcedTarget}) async {
    final token = ++_token;
    _loading = true;
    CurlTurnPages? pages;
    try {
      pages = await widget.prepareTurn(_direction);
      if (!mounted || token != _token) {
        pages?.dispose();
        return;
      }
      _loading = false;
      if (pages == null) {
        setState(_reset);
        return;
      }
      _pages = pages;
      if (forcedTarget != null) {
        setState(
          () => _pose = CurlDragPose(
            _direction > 0 ? 0 : 1,
            .5,
            0,
            0,
            _paperSize.width,
            1,
          ),
        );
        await _finish(null, forcedTarget: forcedTarget);
      } else {
        _applyPose();
        // 加载期间松手的手势必须取消，不能稍后擅自翻页。
        if (!_dragging) await _finish(null);
      }
    } catch (_) {
      pages?.dispose();
      if (mounted && token == _token) {
        // 页面准备失败保留原来的可交互正文；下一次操作可以重试。
        _pages = null;
        setState(_reset);
      }
    }
  }

  void _applyPose() {
    if (widget.slide) {
      final initial = _takeover?.progress ?? (_direction > 0 ? 0.0 : 1.0);
      setState(
        () => _pose = CurlDragPose(
          (initial - _logicalDelta / _paperSize.width).clamp(0, 1),
          .5,
          0,
          0,
          _paperSize.width,
          1,
        ),
      );
      _tracker.add(_pose!, _stamp);
      return;
    }
    final spread = _pages?.spread == true;
    Offset paperPoint(Offset point) => curlPagePoint(
      _paperBounds.size,
      Offset(
        point.dx - _paperBounds.left,
        (point.dy - _paperBounds.top).clamp(0.0, _paperBounds.height),
      ),
      spread: spread,
      rtl: widget.rtl,
    );
    final original = paperPoint(_origin);
    var origin = original;
    var point = paperPoint(_point);
    // 单页从任意位置起手都只施加实际位移，不能将起点到自由边的距离
    // 当作已经拖过的距离；上下留白也不能产生虚假的纵向牵拉。
    if (!spread && _takeover == null) {
      origin = Offset(_direction > 0 ? _paperSize.width : 0, origin.dy);
      point = origin + (point - original);
    }
    // 从固定侧起手仍可翻页，以自由边为控制点施加相同位移。
    if (spread && (_direction > 0 ? origin.dx <= 0 : origin.dx >= 0)) {
      origin = Offset(
        _direction > 0 ? _paperSize.width : -_paperSize.width,
        origin.dy,
      );
      point = origin + (point - original);
    }
    setState(() {
      _pose = _takeover != null
          ? continueCurlDrag(_paperSize, _takeover!, point - origin)
          : _direction > 0
          ? resolveForwardCurlDrag(
              _paperSize,
              origin,
              point,
              previous: widget.allowDiagonalStart ? _pose : null,
            )
          : resolveBackwardCurlDrag(
              _paperSize,
              origin,
              point,
              spread: spread,
              previous: widget.allowDiagonalStart ? _pose : null,
            );
    });
    _tracker.add(_pose!, _stamp);
  }

  Future<void> _finish(double? velocity, {double? forcedTarget}) async {
    // 识别器可能先于外层 Listener 收到 up；等同一事件分发结束再读取释放时间。
    await Future<void>.value();
    if (!mounted) return;
    _dragging = false;
    if (_loading) {
      // 手势已结束，迟到的贴图只释放，不能再画出一次卷页后回弹。
      // 同时撤销加载占用，让下一次手势有自己的准备令牌。
      setState(_reset);
      return;
    }
    if (_pages == null) return;
    final token = ++_token;
    final initial = _direction > 0 ? 0.0 : 1.0;
    final stale =
        _stamp != null &&
        _lastMoveStamp != null &&
        (_stamp! - _lastMoveStamp!).inMilliseconds > 60;
    final releaseVelocity = stale
        ? 0.0
        : velocity == null
        ? null
        : velocity * (widget.rtl ? -1 : 1);
    final target =
        forcedTarget ??
        (releaseVelocity == null || _canceled
            ? initial
            : settleTarget(
                _takeover != null
                    ? _pose!.progress
                    : dragProgress(initial, _logicalDelta, _paperSize.width),
                releaseVelocity,
                _paperSize.width,
              ));
    final commit = _direction > 0 ? target == 1 : target == 0;
    final direction = _direction;
    try {
      if (!MediaQuery.disableAnimationsOf(context)) {
        _release = CurlReleaseMotion(
          start: _pose!,
          velocity: velocity == null
              ? const CurlPoseVelocity()
              : _tracker.velocityAt(_stamp),
          target: target,
          size: _paperSize,
        );
        await _animation.animateWith(_release!).orCancel;
      }
      if (!mounted || token != _token) return;
      if (commit) _pages?.onCommit?.call();
      setState(_reset);
      if (commit) widget.onTurn(direction);
    } on TickerCanceled {
      // 新手势或排版变化已接管；旧收尾不再有提交位置的权利。
    }
  }

  void _pointerDown(PointerDownEvent event) {
    if (widget.rawDrag &&
        event.kind == ui.PointerDeviceKind.mouse &&
        (event.buttons & kPrimaryMouseButton) == 0) {
      return;
    }
    if (widget.rawDrag) {
      _rawPointers.add(event.pointer);
      if (_rawPointers.length > 1) {
        _activeRaw = false;
        _canceled = true;
        unawaited(_finish(null));
        return;
      }
    }
    if (!_dragging && !_loading) {
      _pointer = event.pointer;
      if (_release == null) _origin = event.localPosition;
    }
    if (widget.rawDrag && widget.enabled) {
      _activeRaw = true;
      _rawVelocity = VelocityTracker.withKind(event.kind)
        ..addPosition(event.timeStamp, event.localPosition);
      _start(
        DragStartDetails(
          sourceTimeStamp: event.timeStamp,
          globalPosition: event.position,
          localPosition: event.localPosition,
          kind: event.kind,
        ),
      );
    }
  }

  void _pointerMove(PointerMoveEvent event) {
    if (_rawPointers.length != 1 ||
        event.pointer != _pointer ||
        !widget.enabled) {
      return;
    }
    _rawVelocity?.addPosition(event.timeStamp, event.localPosition);
    _update(
      DragUpdateDetails(
        sourceTimeStamp: event.timeStamp,
        delta: event.delta,
        globalPosition: event.position,
        localPosition: event.localPosition,
      ),
    );
  }

  void _pointerUp(PointerUpEvent event) {
    _rawPointers.remove(event.pointer);
    if (event.pointer != _pointer) return;
    _stamp = event.timeStamp;
    if (widget.rawDrag && _activeRaw) {
      _activeRaw = false;
      unawaited(_finish(_rawVelocity?.getVelocity().pixelsPerSecond.dx ?? 0));
    }
  }

  void _pointerCancel(PointerCancelEvent event) {
    _rawPointers.remove(event.pointer);
    if (event.pointer != _pointer) return;
    _canceled = true;
    _stamp = event.timeStamp;
    if (widget.rawDrag && _activeRaw) {
      _activeRaw = false;
      unawaited(_finish(null));
    }
  }

  void _panZoomStart(PointerPanZoomStartEvent event) {
    if (!widget.enabled || _loading) return;
    _pointer = event.pointer;
    _origin = event.localPosition;
    _activeRaw = true;
    _rawVelocity = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, _origin);
    _start(
      DragStartDetails(
        sourceTimeStamp: event.timeStamp,
        globalPosition: event.position,
        localPosition: event.localPosition,
        kind: event.kind,
      ),
    );
  }

  void _panZoomUpdate(PointerPanZoomUpdateEvent event) {
    if (!_activeRaw || event.pointer != _pointer || !widget.enabled) return;
    if ((event.scale - 1).abs() > .001) {
      _activeRaw = false;
      _canceled = true;
      unawaited(_finish(null));
      return;
    }
    final position = event.localPosition + event.localPan;
    _rawVelocity?.addPosition(event.timeStamp, position);
    _update(
      DragUpdateDetails(
        sourceTimeStamp: event.timeStamp,
        delta: event.localPanDelta,
        globalPosition: event.position + event.pan,
        localPosition: position,
      ),
    );
  }

  void _panZoomEnd(PointerPanZoomEndEvent event) {
    if (!_activeRaw || event.pointer != _pointer) return;
    _activeRaw = false;
    _stamp = event.timeStamp;
    unawaited(_finish(_rawVelocity?.getVelocity().pixelsPerSecond.dx ?? 0));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      if (_size != size) {
        _reset();
        _size = size;
      }
      final pages = _pages, pose = _pose;
      return Listener(
        onPointerDown: _pointerDown,
        onPointerMove: widget.rawDrag ? _pointerMove : null,
        onPointerUp: _pointerUp,
        onPointerCancel: _pointerCancel,
        onPointerPanZoomStart: _panZoomStart,
        onPointerPanZoomUpdate: _panZoomUpdate,
        onPointerPanZoomEnd: _panZoomEnd,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            if (widget.enabled && !widget.rawDrag)
              HorizontalDragGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    HorizontalDragGestureRecognizer
                  >(
                    () => HorizontalDragGestureRecognizer(
                      supportedDevices: const {
                        ui.PointerDeviceKind.touch,
                        ui.PointerDeviceKind.mouse,
                        ui.PointerDeviceKind.stylus,
                        ui.PointerDeviceKind.invertedStylus,
                      },
                      allowedButtonsFilter: (buttons) =>
                          buttons == kPrimaryMouseButton &&
                          (!widget.reserveSelectionModifier ||
                              !HardwareKeyboard.instance.isAltPressed),
                    ),
                    (recognizer) => recognizer
                      ..dragStartBehavior = DragStartBehavior.down
                      ..onStart = (details) {
                        _outerDragging = true;
                        _start(details);
                      }
                      ..onUpdate = _update
                      ..onEnd = (details) {
                        _outerDragging = false;
                        unawaited(_finish(details.primaryVelocity ?? 0));
                      }
                      ..onCancel = () {
                        // 输掉手势竞争时，不能取消正文识别器正在处理的翻页。
                        if (!_outerDragging) return;
                        _outerDragging = false;
                        unawaited(_finish(null));
                      },
                  ),
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              widget.child,
              if (pages != null && pose != null)
                Positioned.fromRect(
                  rect: _paperBounds,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: ClipRect(
                        clipBehavior: Clip.hardEdge,
                        child: CustomPaint(
                          key: Key(
                            widget.slide
                                ? 'reader-page-slide'
                                : 'reader-page-curl',
                          ),
                          painter: widget.slide
                              ? _SlidePainter(
                                  pages: pages,
                                  progress: _direction > 0
                                      ? pose.progress
                                      : 1 - pose.progress,
                                  direction: _direction,
                                  rtl: widget.rtl,
                                  background: widget.paperColor,
                                )
                              : widget.renderer == PageCurlRenderer.shader &&
                                    _shader != null
                              ? CurlShaderPainter(
                                  shader: _shader!,
                                  batchOpaqueSpread:
                                      defaultTargetPlatform ==
                                      TargetPlatform.android,
                                  pixelRatio: MediaQuery.devicePixelRatioOf(
                                    context,
                                  ),
                                  images: pages.spread
                                      ? pages.images
                                      : _direction > 0
                                      ? [pages.current, pages.target]
                                      : [pages.target, pages.current],
                                  progress: pose.progress,
                                  grabY: pose.grabY,
                                  tilt: pose.tilt,
                                  cornerWeight: pose.cornerWeight,
                                  horizontalWeight: pose.horizontalWeight,
                                  diagonalWeight: pose.diagonalWeight,
                                  cornerLimit: pose.cornerLimit,
                                  spread: pages.spread,
                                  rtl: widget.rtl,
                                  opaquePages: true,
                                  mesh: _mesh,
                                  paperColor: widget.paperColor,
                                )
                              : CurlPainter(
                                  images: pages.spread
                                      ? pages.images
                                      : _direction > 0
                                      ? [pages.current, pages.target]
                                      : [pages.target, pages.current],
                                  progress: pose.progress,
                                  grabY: pose.grabY,
                                  tilt: pose.tilt,
                                  cornerWeight: pose.cornerWeight,
                                  horizontalWeight: pose.horizontalWeight,
                                  diagonalWeight: pose.diagonalWeight,
                                  cornerLimit: pose.cornerLimit,
                                  spread: pages.spread,
                                  rtl: widget.rtl,
                                  opaquePages: true,
                                  batchOpaqueSpread:
                                      defaultTargetPlatform ==
                                      TargetPlatform.android,
                                  mesh: _mesh,
                                  paperColor: widget.paperColor,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

// 左右滚动复用翻页准备、取消和提交逻辑，仅将两张页面快照水平平移。
class _SlidePainter extends CustomPainter {
  const _SlidePainter({
    required this.pages,
    required this.progress,
    required this.direction,
    required this.rtl,
    required this.background,
  });
  final CurlTurnPages pages;
  final double progress;
  final int direction;
  final bool rtl;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    final sign = direction * (rtl ? -1 : 1);
    void draw(bool target, double x) {
      canvas.save();
      canvas.translate(x, 0);
      canvas.clipRect(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, Paint()..color = background);
      var images = [target ? pages.target : pages.current];
      if (pages.spread) {
        final start = (target == (direction > 0)) ? 2 : 0;
        images = pages.images.sublist(start, start + 2);
        if (rtl) images = images.reversed.toList();
      }
      for (final (index, image) in images.indexed) {
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromLTWH(
            index * size.width / images.length,
            0,
            size.width / images.length,
            size.height,
          ),
          Paint()..filterQuality = FilterQuality.medium,
        );
      }
      canvas.restore();
    }

    draw(false, -sign * progress * size.width);
    draw(true, sign * (1 - progress) * size.width);
  }

  @override
  bool shouldRepaint(_SlidePainter oldDelegate) => true;
}

// 放在选择容器内，普通拖动交给翻页，长按或 Alt/Option 拖动交给外层选文。
class PageCurlDragRegion extends StatelessWidget {
  const PageCurlDragRegion({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewport = context.findAncestorStateOfType<_PageCurlViewportState>();
    void configure(BaseTapAndDragGestureRecognizer recognizer) {
      var dragging = false;
      recognizer
        ..dragStartBehavior = DragStartBehavior.down
        ..onTapUp = (_) {}
        ..onDragStart = (details) {
          dragging = true;
          if (viewport == null || !viewport.widget.enabled) return;
          final box = viewport.context.findRenderObject()! as RenderBox;
          viewport._start(
            DragStartDetails(
              globalPosition: details.globalPosition,
              localPosition: box.globalToLocal(details.globalPosition),
              sourceTimeStamp: details.sourceTimeStamp,
              kind: details.kind,
            ),
          );
        }
        ..onDragUpdate = (details) {
          if (viewport == null || !viewport.widget.enabled) return;
          final box = viewport.context.findRenderObject()! as RenderBox;
          viewport._update(
            DragUpdateDetails(
              globalPosition: details.globalPosition,
              localPosition: box.globalToLocal(details.globalPosition),
              delta: details.delta,
              sourceTimeStamp: details.sourceTimeStamp,
            ),
          );
        }
        ..onDragEnd = (details) {
          dragging = false;
          if (viewport == null || !viewport.widget.enabled) return;
          unawaited(viewport._finish(details.velocity.pixelsPerSecond.dx));
        }
        ..onCancel = () {
          if (!dragging) return;
          dragging = false;
          if (viewport == null || !viewport.widget.enabled) return;
          unawaited(viewport._finish(null));
        };
    }

    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: {
        _ReadingMouseGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              _ReadingMouseGestureRecognizer
            >(() => _ReadingMouseGestureRecognizer(), configure),
        TapAndHorizontalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              TapAndHorizontalDragGestureRecognizer
            >(
              () => TapAndHorizontalDragGestureRecognizer(
                supportedDevices: const {
                  ui.PointerDeviceKind.touch,
                  ui.PointerDeviceKind.stylus,
                  ui.PointerDeviceKind.invertedStylus,
                },
              ),
              configure,
            ),
      },
      child: child,
    );
  }
}

class _ReadingMouseGestureRecognizer extends TapAndPanGestureRecognizer {
  _ReadingMouseGestureRecognizer()
    : super(supportedDevices: const {ui.PointerDeviceKind.mouse});

  Timer? _longPressTimer;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      !HardwareKeyboard.instance.isAltPressed && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _longPressTimer?.cancel();
    // 长按后让原有选择识别器继续处理同一指针，保留按下位置作为选文起点。
    _longPressTimer = Timer(kLongPressTimeout, () {
      resolve(GestureDisposition.rejected);
    });
  }

  @override
  void acceptGesture(int pointer) {
    _longPressTimer?.cancel();
    super.acceptGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _longPressTimer?.cancel();
    super.didStopTrackingLastPointer(pointer);
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    super.dispose();
  }
}
