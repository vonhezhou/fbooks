part of 'flow_reader_page.dart';

/// 有界正文带，始终使用完整逻辑章节的 v1 坐标。
class FlowWindowChapterView extends StatefulWidget {
  const FlowWindowChapterView({
    super.key,
    required this.reader,
    required this.windows,
    required this.loadChapter,
    this.loadAdjacentChapter,
    required this.initialPosition,
    this.positionRequest = 0,
    this.annotations = const [],
    this.onAnnotate,
    this.onPreviousChapter,
    this.onNextChapter,
    required this.onPositionChanged,
    required this.onChapterSelected,
    this.onLinkSelected,
    required this.preferences,
    this.renderer = PageCurlRenderer.mesh,
    this.previewOnly = false,
    this.snapshotController,
    required this.onPaginationChanged,
  });
  final FlowChapterWindowReader reader;
  final FlowChapterWindowIndex windows;
  final Future<FlowChapter> Function() loadChapter;
  final Future<FlowChapter> Function(int)? loadAdjacentChapter;
  final TextOffsetLocator initialPosition;
  final int positionRequest;
  final List<ReadingAnnotation> annotations;
  final Future<void> Function(TextOffsetLocator, String, bool)? onAnnotate;
  final VoidCallback? onPreviousChapter;
  final VoidCallback? onNextChapter;
  final ValueChanged<TextOffsetLocator> onPositionChanged;
  final ValueChanged<int> onChapterSelected;
  final ValueChanged<FlowLinkTarget>? onLinkSelected;
  final TextReadingPreferences preferences;
  final PageCurlRenderer renderer;
  final bool previewOnly;
  final FlowPageSnapshotController? snapshotController;
  final ValueChanged<FlowPagination> onPaginationChanged;

  @override
  State<FlowWindowChapterView> createState() => _FlowWindowChapterViewState();
}

class _FlowWindowChapterViewState extends State<FlowWindowChapterView> {
  FlowChapter? _body;
  FlowTextIndex? _index;
  late TextOffsetLocator _position;
  int _center = -1;
  int _first = 0;
  int _last = 0;
  int _generation = 0;
  int _bodyGeneration = 0;
  int _request = 0;
  bool _selecting = false;
  bool _pointerDown = false;
  bool _scrolling = false;
  bool _whole = false;
  bool _extendedForSelection = false;
  FlowSelectionBoundaryRequest? _selectionExpansion;
  bool _loading = false;
  bool _changingPosition = false;
  Object? _error;
  VoidCallback? _readyBand;
  FlowChapter? _pendingBand;
  int _pendingDirection = 0;
  VoidCallback? _finishBand;

  @override
  void initState() {
    super.initState();
    _position = widget.initialPosition;
    widget.snapshotController?.prepareBoundary = _prepareSnapshot;
    unawaited(
      _load(
        _initialWindow(),
        whole: _legacyPixelPosition,
        restorePosition: true,
      ),
    );
  }

  bool get _legacyPixelPosition =>
      _position.textRange == null &&
      _position.offset > 0 &&
      _position.offset < 1 << 31;

  @override
  void dispose() {
    _selectionExpansion?.cancel();
    widget.snapshotController?.prepareBoundary = null;
    super.dispose();
  }

  Future<void> _prepareSnapshot(bool fromEnd) async {
    _position = TextOffsetLocator(
      chapterIndex: widget.windows.chapterIndex,
      chapterId: widget.windows.chapterKey,
      offset: fromEnd ? 1 << 31 : 0,
    );
    await _load(
      fromEnd ? widget.windows.ends.length - 1 : 0,
      restorePosition: true,
    );
    await WidgetsBinding.instance.endOfFrame;
  }

  Future<FlowPagePreview?> _prepareTurn(int direction) async {
    FlowChapter body;
    FlowTextIndex? projection;
    final next = direction < 0 ? _first - 1 : _last + 1;
    final pending = _pendingBand;
    if (direction == _pendingDirection && pending != null) {
      final blocks = direction > 0
          ? pending.blocks.skip(_body!.blocks.length).toList()
          : pending.blocks
                .take(pending.blocks.length - _body!.blocks.length)
                .toList();
      body = FlowChapter(
        index: pending.index,
        title: pending.title,
        sourceKey: pending.sourceKey,
        text: flowBlocksText(blocks),
        blocks: blocks,
        embeddedFonts: pending.embeddedFonts,
        layoutFeatures: pending.layoutFeatures,
      );
      projection = FlowTextIndex.window(
        content: body,
        chapterKey: widget.windows.chapterKey,
        revision: widget.windows.revision,
        start: direction > 0 ? _index!.end : widget.windows.start(_first),
        chapterLength: widget.windows.characterCount,
      );
    } else if (!_whole && next >= 0 && next < widget.windows.ends.length) {
      final window = await widget.reader.loadWindow(
        widget.windows.chapterIndex,
        next,
      );
      body = window.content;
      projection = FlowTextIndex.window(
        content: body,
        chapterKey: window.index.chapterKey,
        revision: window.index.revision,
        start: window.start,
        chapterLength: window.index.characterCount,
      );
    } else {
      final chapterIndex = widget.windows.chapterIndex + direction;
      if ((direction < 0 ? widget.onPreviousChapter : widget.onNextChapter) ==
          null) {
        return null;
      }
      final windows = widget.reader.chapterWindows(chapterIndex);
      if (windows != null) {
        final window = await widget.reader.loadWindow(
          chapterIndex,
          direction > 0 ? 0 : windows.ends.length - 1,
        );
        body = window.content;
        projection = FlowTextIndex.window(
          content: body,
          chapterKey: windows.chapterKey,
          revision: windows.revision,
          start: window.start,
          chapterLength: windows.characterCount,
        );
      } else {
        final load = widget.loadAdjacentChapter;
        if (load == null) return null;
        body = await load(direction);
      }
    }
    if (!mounted) return null;
    return (onReady) => FlowChapterRenderer(
      chapter: body,
      windowTextIndex: projection,
      showChapterTitle: projection == null || projection.start == 0,
      initialPosition: TextOffsetLocator(
        chapterIndex: body.index,
        offset: direction > 0 ? 0 : 1 << 31,
      ),
      previewOnly: true,
      preferences: widget.preferences,
      annotations: widget.annotations,
      onPositionChanged: (_) {},
      onChapterSelected: (_) {},
      onPaginationChanged: (_) => onReady(),
    );
  }

  int _initialWindow() {
    final range = _position.textRange;
    if (range != null &&
        range.chapterKey == widget.windows.chapterKey &&
        range.revision == widget.windows.revision &&
        range.version == 1 &&
        range.start <= widget.windows.characterCount) {
      return widget.windows.windowAt(range.start);
    }
    return _position.offset >= 1 << 31 ? widget.windows.ends.length - 1 : 0;
  }

  @override
  void didUpdateWidget(covariant FlowWindowChapterView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.previewOnly != widget.previewOnly) {
      _selectionExpansion?.cancel();
      // 离屏后选择容器被卸载，不会再发出旧手势／选区的结束通知。
      _selecting = false;
      _pointerDown = false;
      _scrolling = false;
    }
    if (oldWidget.positionRequest != widget.positionRequest ||
        (oldWidget.previewOnly && !widget.previewOnly)) {
      _position = widget.initialPosition;
      _selecting = false;
      unawaited(
        _load(
          _initialWindow(),
          whole: _legacyPixelPosition,
          restorePosition: true,
        ),
      );
    }
  }

  Future<void> _load(
    int center, {
    bool whole = false,
    bool restorePosition = false,
  }) async {
    _selectionExpansion?.cancel();
    final generation = ++_generation;
    _readyBand = null;
    _pendingBand = null;
    _pendingDirection = 0;
    _finishBand = null;
    _loading = true;
    _changingPosition = restorePosition;
    try {
      final first = widget.previewOnly ? center : math.max(0, center - 1);
      final last = widget.previewOnly
          ? center
          : math.min(widget.windows.ends.length - 1, center + 1);
      final FlowChapter body;
      final FlowTextIndex index;
      if (whole) {
        body = await widget.loadChapter();
        index = FlowTextIndex(body);
      } else {
        final pieces = <FlowChapterWindow>[];
        // 仓储仅保留三窗。反向先读新前窗会逐个淘汰仍在展示的重叠窗，
        // 导致块身份全部重建；先命中重叠窗，最后读取新窗，再恢复源顺序。
        final order = first < _first
            ? [for (var w = last; w >= first; w--) w]
            : [for (var w = first; w <= last; w++) w];
        for (final w in order) {
          pieces.add(
            await widget.reader.loadWindow(widget.windows.chapterIndex, w),
          );
        }
        pieces.sort((a, b) => a.window.compareTo(b.window));
        final chapter = pieces.first.content;
        body = FlowChapter(
          index: chapter.index,
          title: chapter.title,
          sourceKey: widget.windows.chapterKey,
          text: pieces.map((w) => w.content.text).join('\n'),
          blocks: List.unmodifiable(pieces.expand((w) => w.content.blocks)),
          embeddedFonts: chapter.embeddedFonts,
          layoutFeatures: chapter.layoutFeatures,
        );
        index = FlowTextIndex.window(
          content: body,
          chapterKey: widget.windows.chapterKey,
          revision: widget.windows.revision,
          start: widget.windows.start(first),
          chapterLength: widget.windows.characterCount,
        );
        if (!mounted || generation != _generation) return;
        final range = _position.textRange;
        final forward = first == _first + 1 && last == _last + 1;
        final backward = first == _first - 1 && last == _last - 1;
        final incoming = backward ? pieces.first.content : pieces.last.content;
        if (!restorePosition &&
            !_whole &&
            !widget.previewOnly &&
            widget.preferences.mode != TextReadingMode.scroll &&
            _body != null &&
            (forward || backward) &&
            pieces.length == 3 &&
            incoming.blocks.length > 4 &&
            incoming.blocks.every(
              (block) =>
                  block.kind == FlowBlockKind.paragraph &&
                  !_hasFlowMargin(block),
            ) &&
            range != null &&
            range.start >= widget.windows.start(first + (backward ? 1 : 0)) &&
            range.start <
                (backward
                    ? widget.windows.ends[last]
                    : widget.windows.start(last))) {
          _stageBand(
            pieces,
            body,
            index,
            center,
            first,
            last,
            generation,
            forward ? 1 : -1,
          );
          return;
        }
      }
      if (!mounted || generation != _generation) return;
      void apply() {
        if (!mounted || generation != _generation) return;
        setState(() {
          _center = center;
          _bodyGeneration = generation;
          _first = first;
          _last = last;
          _body = body;
          _index = index;
          _whole = whole;
          _extendedForSelection = false;
          _error = null;
          _loading = false;
          _changingPosition = false;
          _request++;
        });
      }

      // 后台读取可能跨越下一次拖动；显式定位和全选则提交新的交互上下文。
      if (!whole &&
          !restorePosition &&
          (_pointerDown || _scrolling || _selecting)) {
        _readyBand = apply;
      } else {
        apply();
      }
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  void _stageBand(
    List<FlowChapterWindow> pieces,
    FlowChapter completeBody,
    FlowTextIndex completeIndex,
    int center,
    int first,
    int last,
    int generation,
    int direction,
  ) {
    final forward = direction > 0;
    final incoming = (forward ? pieces.last : pieces.first).content.blocks;
    final retained = (forward ? pieces.take(pieces.length - 1) : pieces.skip(1))
        .expand((piece) => piece.content.blocks)
        .toList();
    var count = 0;
    var initial = true;
    var completed = false;
    void publish({bool finish = false}) {
      if (completed || !mounted || generation != _generation) return;
      if (!finish && (_pointerDown || _scrolling || _selecting)) {
        _readyBand = () =>
            WidgetsBinding.instance.scheduleFrameCallback((_) => publish());
        return;
      }
      if (finish) count = incoming.length;
      final done = count == incoming.length;
      final blocks = forward
          ? [...retained, ...incoming.take(count)]
          : [...incoming.skip(incoming.length - count), ...retained];
      final body = done
          ? completeBody
          : FlowChapter(
              index: completeBody.index,
              title: completeBody.title,
              sourceKey: completeBody.sourceKey,
              text: flowBlocksText(blocks),
              blocks: List.unmodifiable(blocks),
              embeddedFonts: completeBody.embeddedFonts,
              layoutFeatures: completeBody.layoutFeatures,
            );
      final index = done
          ? completeIndex
          : FlowTextIndex.window(
              content: body,
              chapterKey: widget.windows.chapterKey,
              revision: widget.windows.revision,
              start: forward
                  ? completeIndex.start
                  : completeIndex.end -
                        FlowTextIndex.normalize(body.text).length,
              chapterLength: widget.windows.characterCount,
            );
      setState(() {
        _center = center;
        _first = first;
        _last = last;
        _bodyGeneration = generation;
        _body = body;
        _index = index;
        _extendedForSelection = false;
        _error = null;
        _loading = !done;
        _changingPosition = false;
        _pendingBand = done ? null : completeBody;
        _pendingDirection = done ? 0 : direction;
        _finishBand = done ? null : () => publish(finish: true);
        if (initial) {
          _request++;
          initial = false;
        }
      });
      if (done) {
        completed = true;
        _readyBand = null;
      } else {
        // 先退出另一侧旧窗，再从保留正文向外分帧排版新窗；不扩大三窗上限。
        // 每次最多四段，触摸／选文期间仍沿用原有的交接守卫。
        count = math.min(count + 4, incoming.length);
        WidgetsBinding.instance.scheduleFrameCallback((_) => publish());
      }
    }

    publish();
  }

  Future<bool> _expandSelection(FlowSelectionBoundaryRequest request) async {
    if (_pendingBand != null &&
        request.isActive &&
        request.range.start < request.range.end &&
        _index!.validate(request.range) == TextRangeStatus.resolved &&
        request.range.start >= _index!.start &&
        request.range.end <= _index!.end) {
      final pendingDirection = _pendingDirection;
      _finishBand!();
      // 部分窗口的剩余正文就是该方向需要的相邻内容，不能跳到再下一窗。
      if (request.direction == pendingDirection) return true;
    }
    final body = _body;
    final index = _index;
    if (!request.isActive ||
        _whole ||
        body == null ||
        index == null ||
        _selectionExpansion != null ||
        request.range.start == request.range.end ||
        request.range.chapterKey != widget.windows.chapterKey ||
        request.range.revision != widget.windows.revision ||
        index.validate(request.range) != TextRangeStatus.resolved ||
        request.range.start < index.start ||
        request.range.end > index.end) {
      return false;
    }
    final next = request.direction < 0 ? _first - 1 : _last + 1;
    if (next < 0 || next >= widget.windows.ends.length) return false;
    final reader = widget.reader;
    final windows = widget.windows;
    final generation = ++_generation;
    _readyBand = null;
    _loading = true;
    _selectionExpansion = request;
    try {
      final window = await reader.loadWindow(windows.chapterIndex, next);
      if (!mounted ||
          !request.isActive ||
          generation != _generation ||
          !identical(reader, widget.reader) ||
          !identical(windows, widget.windows)) {
        return false;
      }
      if (window.window != next ||
          window.index.chapterIndex != windows.chapterIndex ||
          window.index.characterCount != windows.characterCount ||
          window.index.chapterKey != windows.chapterKey ||
          window.index.revision != windows.revision ||
          window.start != windows.start(next) ||
          window.end != windows.ends[next] ||
          FlowTextIndex(window.content).text.length !=
              window.end - window.start) {
        throw StateError('Selection window does not match chapter snapshot');
      }
      final pieces = request.direction < 0
          ? [window.content, body]
          : [body, window.content];
      final expanded = FlowChapter(
        index: body.index,
        title: body.title,
        sourceKey: body.sourceKey,
        text: pieces.map((p) => p.text).join('\n'),
        blocks: List.unmodifiable(pieces.expand((p) => p.blocks)),
        embeddedFonts: body.embeddedFonts,
        layoutFeatures: body.layoutFeatures,
      );
      setState(() {
        _first = math.min(_first, next);
        _last = math.max(_last, next);
        _body = expanded;
        _index = FlowTextIndex.window(
          content: expanded,
          chapterKey: windows.chapterKey,
          revision: windows.revision,
          start: windows.start(_first),
          chapterLength: windows.characterCount,
        );
        _bodyGeneration = generation;
        _extendedForSelection = true;
        // 连续选区扩展不构成显式导航，保留当前正文视口与选择容器。
      });
      return true;
    } catch (error) {
      if (mounted && request.isActive && generation == _generation) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)
                  .unableToLoadChapter(error.toString()),
            ),
          ),
        );
      }
      return false;
    } finally {
      if (generation == _generation) _loading = false;
      if (identical(_selectionExpansion, request)) _selectionExpansion = null;
    }
  }

  void _rebalance() {
    if (!mounted || _selecting || _pointerDown || _scrolling) return;
    final ready = _readyBand;
    if (ready != null) {
      _readyBand = null;
      ready();
    }
    if (_whole || _loading) return;
    final range = _position.textRange;
    if (range == null ||
        range.version != 1 ||
        range.chapterKey != widget.windows.chapterKey ||
        range.revision != widget.windows.revision ||
        range.start > widget.windows.characterCount) {
      return;
    }
    final center = widget.windows.windowAt(range.start);
    if (_extendedForSelection || center != _center) unawaited(_load(center));
  }

  TextOffsetLocator _at(int offset) => TextOffsetLocator(
    chapterIndex: widget.windows.chapterIndex,
    chapterId: widget.windows.chapterKey,
    offset: 0,
    textRange: TextRange(
      chapterKey: widget.windows.chapterKey,
      revision: widget.windows.revision,
      start: offset,
      end: offset,
    ),
  );

  void _boundary(int direction) {
    if (direction == _pendingDirection && _pendingBand != null) {
      _position = _at(direction > 0 ? _index!.end : _index!.start - 1);
      unawaited(_load(_center, restorePosition: true));
      return;
    }
    if (_whole ||
        (direction < 0
            ? _first == 0
            : _last == widget.windows.ends.length - 1)) {
      (direction < 0 ? widget.onPreviousChapter : widget.onNextChapter)?.call();
      return;
    }
    final next = direction < 0 ? _first - 1 : _last + 1;
    _position = _at(
      direction < 0
          ? widget.windows.ends[next] - 1
          : widget.windows.start(next),
    );
    unawaited(_load(next, restorePosition: true));
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Text(
          AppLocalizations.of(context).unableToLoadChapter(_error.toString()),
        ),
      );
    }
    final body = _body;
    final index = _index;
    if (body == null || index == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final generation = _bodyGeneration;
    return Listener(
      onPointerDown: (_) => _pointerDown = true,
      onPointerUp: (_) {
        _pointerDown = false;
        _rebalance();
      },
      onPointerCancel: (_) {
        _pointerDown = false;
        _rebalance();
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollStartNotification) _scrolling = true;
          if (notification is ScrollEndNotification) {
            _scrolling = false;
            WidgetsBinding.instance.addPostFrameCallback((_) => _rebalance());
          }
          return false;
        },
        child: FlowChapterRenderer(
          chapter: body,
          prepareWindowBoundary: _prepareTurn,
          onSelectionBoundary: _whole ? null : _expandSelection,
          windowTextIndex: index,
          showChapterTitle: index.start == 0,
          initialPosition: _position,
          positionRequest: _request,
          annotations: widget.annotations,
          onAnnotate: widget.onAnnotate,
          preferences: widget.preferences,
          renderer: widget.renderer,
          previewOnly: widget.previewOnly,
          snapshotController: widget.snapshotController,
          onChapterSelected: widget.onChapterSelected,
          onLinkSelected: widget.onLinkSelected,
          onSelectionChanged: (selected) {
            _selecting = selected;
            if (!selected) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _rebalance());
            }
          },
          // 全选仍指完整章节；只有显式全选才使用较重的完整章展示。
          onSelectAll: _whole
              ? null
              : () async {
                  await _load(_center, whole: true);
                  if (_error != null) {
                    throw StateError('Unable to load full selection');
                  }
                },
          onPreviousChapter: index.start > 0 || widget.onPreviousChapter != null
              ? () => _boundary(-1)
              : null,
          onNextChapter:
              index.end < index.chapterLength || widget.onNextChapter != null
              ? () => _boundary(1)
              : null,
          onPositionChanged: (position) {
            if (generation != _bodyGeneration || _changingPosition) return;
            _position = position;
            widget.onPositionChanged(position);
            if (widget.preferences.mode != TextReadingMode.scroll) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _rebalance());
            }
          },
          onPaginationChanged: (pagination) {
            if (generation != _bodyGeneration || _changingPosition) return;
            if (_whole) {
              widget.onPaginationChanged(pagination);
              return;
            }
            final length = math.max(1, index.text.length);
            final count = math.max(
              1,
              (pagination.pageCount * index.chapterLength / length).ceil(),
            );
            final preceding = (index.start * pagination.pageCount / length)
                .round();
            widget.onPaginationChanged(
              FlowPagination(
                isEstimated: true,
                pageIndex: (preceding + pagination.pageIndex).clamp(
                  0,
                  count - 1,
                ),
                pageCount: count,
                progression: pagination.progression == null
                    ? null
                    : ((index.start + length * pagination.progression!) /
                              index.chapterLength)
                          .clamp(0, 1),
                canGoBack: pagination.canGoBack,
                canGoForward: pagination.canGoForward,
                onPreviousPage: pagination.onPreviousPage,
                onNextPage: pagination.onNextPage,
                scrollBy: pagination.scrollBy,
                onPageSelected: (page) {
                  _position = _at(
                    (page / count * index.chapterLength).round().clamp(
                      0,
                      index.chapterLength,
                    ),
                  );
                  unawaited(
                    _load(
                      widget.windows.windowAt(_position.textRange!.start),
                      restorePosition: true,
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
