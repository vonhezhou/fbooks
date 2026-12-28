part of 'flow_reader_page.dart';

bool _allowsFixed(FlowChapter chapter, EpubPageLayout mode) =>
    chapter.layoutFeatures.length == 1 &&
    chapter.layoutFeatures.contains(FlowLayoutFeature.fixedLayout) &&
    chapter.sourceKey?.startsWith('epub:') == true &&
    switch (mode) {
      EpubPageLayout.reflow => false,
      EpubPageLayout.automatic => chapter.fixedLayoutHtml != null,
      EpubPageLayout.fixed =>
        chapter.fixedLayoutHtml != null || chapter.hasTransitionalHtml,
    };

/// 适配方式属于本次阅读，局部放大和平移只属于当前页面。
class _FixedViewSettings extends InheritedWidget {
  const _FixedViewSettings({
    required this.fitWidth,
    required this.reset,
    required super.child,
  });
  final bool fitWidth;
  final int reset;

  @override
  bool updateShouldNotify(_FixedViewSettings oldWidget) =>
      fitWidth != oldWidget.fitWidth || reset != oldWidget.reset;
}

/// 固定页只改变视口。整页对应一个 spine 项，所有写入都经当前原文索引。
class _FlowFixedReader extends StatefulWidget {
  const _FlowFixedReader({
    required super.key,
    required this.layout,
    required this.reader,
    required this.index,
    required this.onFailure,
  });

  final FixedPageLayout layout;
  final FlowChapterRenderer reader;
  final FlowTextIndex index;
  final VoidCallback onFailure;

  @override
  State<_FlowFixedReader> createState() => _FlowFixedReaderState();
}

class _FlowFixedReaderState extends State<_FlowFixedReader> {
  FlowChapterRenderer get reader => widget.reader;
  int get current => reader.chapter.index;
  bool get scroll => reader.preferences.mode == TextReadingMode.scroll;
  int get leading => reader.onPreviousChapter == null ? 0 : 1;
  final _pageKey = GlobalKey();
  late final Widget page = widget.layout.buildPage(
    _hit,
    onAmbiguous: _preview,
    selectionKey: _pageKey,
    onFailure: () {
      if (mounted) widget.onFailure();
    },
  );
  final neighbors = <int, Future<FixedPageLayout?>>{};
  ScrollController? controller;
  FixedSpreadPartner? partner;
  Widget? spread;
  Size? spreadSize;
  bool zoomed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final range = reader.initialPosition.textRange;
      final start = reader.initialPosition.offset >= 1 << 31
          ? widget.index.end
          : 0;
      _save(range ?? widget.index.range(start, start));
      _publish();
      final session = reader.fixedSession;
      if (reader.preferences.usesDoublePage &&
          context.size!.width > context.size!.height &&
          widget.layout.canPair &&
          session is FlowFixedSpreadSource) {
        unawaited(_pair(session));
      }
    });
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  void _save(TextRange range) {
    reader.onPositionChanged(
      TextOffsetLocator(
        chapterIndex: current,
        chapterId: widget.index.chapterKey,
        offset: 0,
        textRange: range,
      ),
    );
  }

  Offset? _longPress(LongPressStartDetails details) {
    ReaderTapRegion.consumeTap(context);
    final page = _pageKey.currentContext?.findRenderObject() as RenderBox?;
    var ambiguous = false;
    final point = page == null
        ? null
        : widget.layout.wordPoint(page, details.globalPosition, () {
            ambiguous = true;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(AppLocalizations.of(context).epubZoomToSelect),
                ),
              );
          });
    if (point == null && !ambiguous) _preview();
    return point;
  }

  void _preview() {
    ReaderTapRegion.consumeTap(context);
    reader.onPreviewLayout?.call(widget.layout);
  }

  void _hit(TextRange range) {
    ReaderTapRegion.consumeTap(context);
    _save(widget.index.range(range.start, range.end));
  }

  Future<FixedPageLayout?> _neighbor(int index) =>
      neighbors.putIfAbsent(index, () async {
        final session = reader.fixedSession;
        if (session == null ||
            index < 0 ||
            index >= session.document.chapters.length) {
          return null;
        }
        try {
          final chapter = await session.loadChapter(index);
          if (!mounted ||
              chapter.index != index ||
              chapter.sourceKey != session.document.chapters[index].sourceKey ||
              !_allowsFixed(chapter, reader.preferences.epubPageLayout)) {
            return null;
          }
          return await FixedPageLayout.prepare(chapter);
        } catch (_) {
          // 预读失败不能阻断当前页。正式进入目标章节时由原加载路径处理。
          return null;
        }
      });

  Future<void> _pair(FlowFixedSpreadSource session) async {
    final FixedSpreadPartner? other;
    try {
      other = await session.fixedSpreadPartner(current);
    } catch (_) {
      return;
    }
    if (!mounted || other == null || (other.index - current).abs() != 1) return;
    final layout = await _neighbor(other.index);
    if (!mounted || layout == null || !layout.canPair) return;
    final neighbor = layout.buildPage(
      (_) {},
      onFailure: () {
        if (!mounted || partner == null) return;
        setState(() {
          partner = null;
          spread = null;
          spreadSize = null;
        });
        _publish();
      },
    );
    setState(() {
      partner = other;
      spreadSize = Size(
        layout.size.width + widget.layout.size.width,
        math.max(layout.size.height, widget.layout.size.height),
      );
      spread = FittedBox(
        key: const Key('epub-fixed-spread'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: other!.onLeft ? [neighbor, page] : [page, neighbor],
        ),
      );
    });
    _publish();
  }

  VoidCallback? _turn(int direction) {
    final adjacent = direction < 0
        ? reader.onPreviousChapter
        : reader.onNextChapter;
    if (partner?.index != current + direction) return adjacent;
    final target = current + 2 * direction;
    if (target < 0 || target >= reader.fixedSession!.document.chapters.length) {
      return null;
    }
    return () => reader.onChapterSelected(target);
  }

  void _publish() {
    final previous = _turn(-1);
    final next = _turn(1);
    reader.onPaginationChanged?.call(
      FlowPagination(
        fixedLayout: true,
        fixedPartner: partner?.index,
        pageIndex: 0,
        pageCount: 1,
        progression: 1,
        canGoBack: previous != null,
        canGoForward: next != null,
        onPreviousPage: () {
          if (mounted && !zoomed) _turn(-1)?.call();
        },
        onNextPage: () {
          if (mounted && !zoomed) _turn(1)?.call();
        },
        onPageSelected: (_) {
          if (mounted) _publish();
        },
        scrollBy: scroll ? _scrollBy : null,
      ),
    );
  }

  ReaderScrollResult _scrollBy(double distance) {
    if (zoomed) return ReaderScrollResult.end;
    final c = controller;
    if (!mounted || c == null || !c.hasClients) {
      return ReaderScrollResult.waiting;
    }
    if (c.position.extentAfter == 0) return ReaderScrollResult.end;
    c.jumpTo(math.min(c.position.maxScrollExtent, c.offset + distance));
    return ReaderScrollResult.moved;
  }

  // 仅驻留当前页和相邻两页。滚动停止后才交接章节，预读不会写入进度。
  Widget _strip(double height, bool locked, Widget currentPage) {
    final previous = controller;
    if (previous == null || previous.initialScrollOffset != leading * height) {
      controller = ScrollController(
        initialScrollOffset: leading * height,
        keepScrollOffset: false,
      );
      // 切换适配方式时，新列表按新页高定位，旧列表卸载后再释放控制器。
      if (previous != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      }
    }
    return NotificationListener<ScrollEndNotification>(
      onNotification: (event) {
        if (locked || event.depth != 0 || height <= 0) return false;
        final center =
            event.metrics.pixels + event.metrics.viewportDimension / 2;
        final delta = (center / height).floor() - leading;
        if (delta != 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !zoomed) _turn(delta.sign)?.call();
          });
        }
        return false;
      },
      child: ListView.builder(
        controller: controller,
        physics: locked ? const NeverScrollableScrollPhysics() : null,
        itemExtent: height,
        itemCount: leading + 1 + (reader.onNextChapter == null ? 0 : 1),
        itemBuilder: (context, slot) {
          if (slot == leading) return currentPage;
          final index = current + slot - leading;
          return FutureBuilder<FixedPageLayout?>(
            future: _neighbor(index),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              return snapshot.data?.buildPage((_) {}) ??
                  Center(
                    child: Text(
                      reader.fixedSession?.document.chapters[index].title ??
                          reader.chapter.title,
                    ),
                  );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<_FixedViewSettings>();
    final width = settings?.fitWidth ?? false;
    final size = spreadSize ?? widget.layout.size;
    return ColoredBox(
      key: const Key('epub-fixed-reader'),
      color: _backgroundColor(reader.preferences.appearance),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = constraints.biggest;
          if (viewport.isEmpty) return const SizedBox.shrink();
          final fit = pageFitScale(size, viewport, fitWidth: width);
          final extent = math.max(viewport.height, size.height * fit);
          double scrollOffset() => controller?.hasClients == true
              ? controller!.offset - leading * extent
              : 0.0;
          return _FixedCanvas(
            key: ValueKey((width, settings?.reset, size, viewport)),
            viewport: viewport,
            pageSize: size * fit,
            onLongPress: _longPress,
            onTurn: scroll
                ? null
                : (forward) =>
                      _turn(forward != reader.preferences.rightToLeft ? 1 : -1)
                          ?.call(),
            onZoom: (value) => zoomed = value,
            fontAt: (point) {
              final origin = Offset(
                (viewport.width - size.width * fit) / 2,
                (extent - size.height * fit) / 2,
              );
              final font = widget.layout.fontSizeNear(
                (point - origin + Offset(0, scrollOffset())) / fit,
              );
              return font == null ? null : font * fit;
            },
            scrollOffset: scrollOffset,
            strip: scroll
                ? (locked, current) => _strip(extent, locked, current)
                : null,
            child: spread ?? page,
          );
        },
      ),
    );
  }
}

/// 只变换页面画布，文字命中仍由原始布局按变换后的坐标处理。
class _FixedCanvas extends StatefulWidget {
  const _FixedCanvas({
    required super.key,
    required this.viewport,
    required this.pageSize,
    required this.onLongPress,
    required this.onTurn,
    required this.onZoom,
    required this.fontAt,
    required this.scrollOffset,
    required this.strip,
    required this.child,
  });

  final Size viewport;
  final Size pageSize;
  final Offset? Function(LongPressStartDetails) onLongPress;
  final ValueChanged<bool>? onTurn;
  final ValueChanged<bool> onZoom;
  final double? Function(Offset) fontAt;
  final double Function() scrollOffset;
  final Widget Function(bool, Widget)? strip;
  final Widget child;

  @override
  State<_FixedCanvas> createState() => _FixedCanvasState();
}

class _FixedCanvasState extends State<_FixedCanvas> {
  double scale = 1;
  Offset shift = Offset.zero;
  Offset tap = Offset.zero;
  double startScale = 1;
  Offset anchor = Offset.zero;
  Offset drag = Offset.zero;
  bool turning = false;
  _FixedPress? press;

  bool get scroll => widget.strip != null;
  // 滚动列表中的当前页中心不一定落在视口中心。只变换这一页，避免整段列表被一起放大、裁切。
  double get centerDelta => scroll
      ? math.max(0.0, widget.pageSize.height - widget.viewport.height) / 2 -
            widget.scrollOffset()
      : 0;
  Offset get center => widget.viewport.center(Offset(0, centerDelta));
  // 宽度适配时页面顶部与视口对齐，连续滚动交由列表处理纵向位置。
  double get overflowY =>
      scroll ? 0 : math.max(0, widget.pageSize.height - widget.viewport.height);
  Offset get initial => Offset(0, overflowY / 2);

  @override
  void initState() {
    super.initState();
    shift = initial;
    widget.onZoom(false);
  }

  void _transform(double factor, Offset offset) {
    final size = widget.pageSize;
    final viewport = widget.viewport;
    final x = math.max(0.0, (size.width * factor - viewport.width) / 2);
    final y = math.max(0.0, (size.height * factor - viewport.height) / 2);
    final delta = centerDelta;
    setState(() {
      scale = factor;
      shift = scroll && factor == 1
          ? Offset.zero
          : Offset(
              offset.dx.clamp(-x, x),
              offset.dy.clamp(-y - delta, y - delta),
            );
    });
    widget.onZoom(scale > 1);
  }

  void _doubleTap() {
    ReaderTapRegion.consumeTap(context);
    if (scale > 1) {
      _transform(1, initial);
      return;
    }
    final font = widget.fontAt(tap - shift + initial);
    // 以正文排版字号 16 为放大参考。图片或大字仍可双击查看局部。
    final factor = fixedDoubleTapScale(font);
    final focus = tap - center;
    _transform(factor, focus - (focus - shift) * factor);
  }

  @override
  Widget build(BuildContext context) {
    final base = scroll
        ? 1.0
        : math.max(1.0, widget.pageSize.height / widget.viewport.height);
    final transformed = ClipRect(
      child: Transform.translate(
        offset: shift,
        child: Transform.scale(scale: base * scale, child: widget.child),
      ),
    );
    // 在当前页内启用系统选区，列表和滚动位置保持不变，邻页不参与选取。
    final start = press;
    final current = start == null
        ? transformed
        : _FixedSelectionArea(
            start: start,
            onPan: scale > 1 || overflowY > 0
                ? (delta) => _transform(scale, shift + delta)
                : null,
            onDismiss: () => setState(() => press = null),
            child: transformed,
          );
    final content =
        widget.strip?.call(scale > 1 || start != null, current) ?? current;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // 长按后不更换识别器，原指针继续拖选。松手后的手柄交给 SelectionArea。
      onLongPressStart: (details) {
        if (press != null) return;
        final point = widget.onLongPress(details);
        if (point != null) setState(() => press = _FixedPress(point));
      },
      onLongPressMoveUpdate: (details) => press?.move(details.globalPosition),
      onLongPressEnd: (_) => press?.release(),
      onLongPressCancel: () {
        if (press?.released == false) setState(() => press = null);
      },
      onDoubleTapDown: start != null
          ? null
          : (event) => tap = event.localPosition,
      onDoubleTap: start != null ? null : _doubleTap,
      onScaleStart: start != null
          ? null
          : (event) {
              startScale = scale;
              anchor = (event.localFocalPoint - center - shift) / scale;
              drag = Offset.zero;
              turning = !scroll && scale == 1 && event.pointerCount == 1;
            },
      onScaleUpdate: start != null
          ? null
          : (event) {
              if (event.pointerCount != 1 || event.scale != 1) turning = false;
              drag += event.focalPointDelta;
              final factor = (startScale * event.scale).clamp(
                1.0,
                fixedMagnificationMax.toDouble(),
              );
              if (factor == 1 && scale == 1 && overflowY == 0) return;
              _transform(
                factor,
                event.localFocalPoint - center - anchor * factor,
              );
            },
      onScaleEnd: start != null
          ? null
          : (event) {
              if (!turning || event.pointerCount != 0) return;
              final velocity = event.velocity.pixelsPerSecond;
              final fast =
                  velocity.dx.abs() >= 400 &&
                  velocity.dx.abs() > velocity.dy.abs();
              if (drag.dx.abs() <= drag.dy.abs() ||
                  (!fast && drag.dx.abs() < 32)) {
                return;
              }
              widget.onTurn?.call((fast ? velocity.dx : drag.dx) < 0);
            },
      child: content,
    );
  }
}

/// 长按可能在选区树登记完之前已移动或松手，保留最新落点。
class _FixedPress {
  _FixedPress(this.origin);
  final Offset origin;
  Offset? focus;
  bool released = false;
  VoidCallback? onChange;

  void move(Offset point) {
    if (released || (focus == null && (point - origin).distance < 4)) return;
    focus = point;
    onChange?.call();
  }

  void release() {
    if (released) return;
    released = true;
    onChange?.call();
  }
}

class _FixedSelectionArea extends StatefulWidget {
  const _FixedSelectionArea({
    required this.start,
    required this.onPan,
    required this.onDismiss,
    required this.child,
  });
  final _FixedPress start;
  final ValueChanged<Offset>? onPan;
  final VoidCallback onDismiss;
  final Widget child;

  @override
  State<_FixedSelectionArea> createState() => _FixedSelectionAreaState();
}

class _FixedSelectionAreaState extends State<_FixedSelectionArea> {
  final _area = GlobalKey<SelectionAreaState>();
  final _lens = MagnifierController();
  final _lensInfo = ValueNotifier(MagnifierInfo.empty);
  late final _selection = _FixedSelectionDelegate(widget.start);
  late final _controls = flowSelectionHandleControls(
    context,
    _selection,
    cupertino: Theme.of(context).platform == TargetPlatform.iOS,
  );

  @override
  void initState() {
    super.initState();
    // 子段落和外层选区容器分别在帧末登记，等两层布局都提交后再显示手柄。
    _selectWord();
  }

  Future<void> _selectWord() async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    widget.start.onChange = _update;
    _update();
    if (mounted && _selection.value.status == SelectionStatus.uncollapsed) {
      if (Theme.of(context).platform == TargetPlatform.android) {
        unawaited(HapticFeedback.vibrate());
      } else if (Theme.of(context).platform == TargetPlatform.iOS) {
        unawaited(HapticFeedback.mediumImpact());
      }
    }
  }

  void _update() {
    if (!widget.start.released) {
      _selection.updatePress();
      final platform = Theme.of(context).platform;
      if ((platform == TargetPlatform.android ||
              platform == TargetPlatform.iOS) &&
          _selection.value.status == SelectionStatus.uncollapsed) {
        // 首次长按由画布识别，松手后才交给 SelectionArea 管理手柄和菜单。
        final finger = widget.start.focus ?? widget.start.origin;
        final point = _selection._snapToLine(finger);
        final box = context.findRenderObject()! as RenderBox;
        final bounds = box.localToGlobal(Offset.zero) & box.size;
        _lensInfo.value = MagnifierInfo(
          globalGesturePosition: finger,
          caretRect: point & Size.zero,
          fieldBounds: bounds,
          currentLineBoundaries: bounds,
        );
        if (_lens.overlayEntry == null) {
          _lens.show(
            context: context,
            builder: (context) =>
                TextMagnifier.adaptiveMagnifierConfiguration.magnifierBuilder(
                  context,
                  _lens,
                  _lensInfo,
                ) ??
                const SizedBox.shrink(),
          );
        }
      }
      return;
    }
    _lens.hide();
    _area.currentState!.selectableRegion.selectAll(
      SelectionChangedCause.toolbar,
    );
    if (!_selection.value.hasSelection) widget.onDismiss();
  }

  @override
  void dispose() {
    widget.start.onChange = null;
    _lens.hide();
    _lensInfo.dispose();
    _selection.dispose();
    super.dispose();
  }

  Widget _anchor(LayerLink link, SelectionPoint point) => Positioned(
    left: point.localPosition.dx,
    top: point.localPosition.dy,
    child: CompositedTransformTarget(
      link: link,
      child: const SizedBox.shrink(),
    ),
  );

  @override
  Widget build(BuildContext context) => SelectionArea(
    key: _area,
    selectionControls: switch (Theme.of(context).platform) {
      TargetPlatform.android ||
      TargetPlatform.fuchsia ||
      TargetPlatform.iOS => _controls,
      _ => null,
    },
    onSelectionChanged: (content) {
      ReaderTapRegion.consumeTap(context);
      if (content?.plainText.isNotEmpty != true) widget.onDismiss();
    },
    child: SelectionContainer(
      delegate: _selection,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => ReaderTapRegion.consumePointerDown(context),
        child: ListenableBuilder(
          listenable: _selection,
          child: MediaQuery(
            // Pan 默认阈值是横拖的两倍。让正文平移与 SelectionArea 横拖同一时刻竞争。
            data: MediaQuery.of(context).copyWith(
              gestureSettings: DeviceGestureSettings(
                touchSlop:
                    (MediaQuery.gestureSettingsOf(context).touchSlop ??
                        kTouchSlop) /
                    2,
              ),
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onDismiss,
              dragStartBehavior: DragStartBehavior.down,
              onPanUpdate: widget.onPan == null
                  ? null
                  : (details) {
                      widget.onPan!(details.delta);
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _selection.layoutDidChange();
                      });
                    },
              child: IgnorePointer(child: widget.child),
            ),
          ),
          builder: (context, child) => Stack(
            fit: StackFit.expand,
            children: [
              child!,
              if (_selection.startLink case final link?)
                if (_selection.value.startSelectionPoint case final point?)
                  _anchor(link, point),
              if (_selection.endLink case final link?)
                if (_selection.value.endSelectionPoint case final point?)
                  _anchor(link, point),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 通过工具栏入口让系统建立选区手柄。仅首次把选择范围限制为长按的词，后续全选按原语义处理。
class _FixedSelectionDelegate extends StaticSelectionContainerDelegate {
  _FixedSelectionDelegate(this.start);
  _FixedPress? start;
  LayerLink? startLink;
  LayerLink? endLink;

  // 手柄跟随视口坐标，避免画布变换把手柄和它收到的拖动增量也一起缩放。
  @override
  void pushHandleLayers(LayerLink? startHandle, LayerLink? endHandle) {
    startLink = startHandle;
    endLink = endHandle;
  }

  @override
  SelectionResult handleSelectionEdgeUpdate(SelectionEdgeUpdateEvent event) {
    // 手柄从行底起算，系统按未缩放的行高回退半行。横拖时稍微偏出行框，
    // 段落就会把端点固定在首尾。按屏幕上的实际行框修正纵坐标，保留横向落点。
    final point = event.globalPosition;
    final isStart = event.type == SelectionEventType.startEdgeUpdate;
    final previous = isStart
        ? value.startSelectionPoint
        : value.endSelectionPoint;
    SelectionEdgeUpdateEvent edge(Offset position) => isStart
        ? SelectionEdgeUpdateEvent.forStart(
            globalPosition: position,
            granularity: event.granularity,
          )
        : SelectionEdgeUpdateEvent.forEnd(
            globalPosition: position,
            granularity: event.granularity,
          );
    final result = super.handleSelectionEdgeUpdate(edge(_snapToLine(point)));
    // 手柄回摆时可能短暂碰到另一端。保留上一个有效端点，不能因此卸载整个选区。
    if (previous != null &&
        value.status == SelectionStatus.uncollapsed &&
        getSelectionGeometry().status == SelectionStatus.collapsed) {
      final last = MatrixUtils.transformPoint(
        getTransformTo(null),
        previous.localPosition,
      );
      return super.handleSelectionEdgeUpdate(
        edge(_snapToLine(last - Offset(0, previous.lineHeight / 2))),
      );
    }
    return result;
  }

  Offset _snapToLine(Offset point) {
    var nearest = kTouchSlop;
    var adjusted = point;
    for (final text in selectables) {
      final transform = text.getTransformTo(null);
      for (final box in text.boundingBoxes) {
        final rect = MatrixUtils.transformRect(transform, box);
        final distance = (point.dy - point.dy.clamp(rect.top, rect.bottom))
            .abs();
        if (distance == 0) return point;
        if (distance < nearest) {
          nearest = distance;
          adjusted = Offset(point.dx, rect.center.dy);
        }
      }
    }
    return adjusted;
  }

  void updatePress() {
    final press = start!;
    dispatchSelectionEvent(
      SelectWordSelectionEvent(globalPosition: press.origin),
    );
    if (press.focus case final focus?) {
      dispatchSelectionEvent(
        SelectionEdgeUpdateEvent.forEnd(
          globalPosition: focus,
          granularity: TextGranularity.word,
        ),
      );
    }
  }

  @override
  SelectionResult handleSelectAll(SelectAllSelectionEvent event) {
    final press = start;
    if (press == null) return super.handleSelectAll(event);
    start = null;
    final result = super.handleSelectWord(
      SelectWordSelectionEvent(globalPosition: press.origin),
    );
    if (press.focus case final focus?) {
      return handleSelectionEdgeUpdate(
        SelectionEdgeUpdateEvent.forEnd(
          globalPosition: focus,
          granularity: TextGranularity.word,
        ),
      );
    }
    return result;
  }
}
