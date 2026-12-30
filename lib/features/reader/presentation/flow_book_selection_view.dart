part of 'flow_reader_page.dart';

/// 活动选区的跨章正文带，持久化回调始终使用真实章节定位。
class FlowBookSelectionView extends StatefulWidget {
  const FlowBookSelectionView({
    super.key,
    required this.session,
    required this.initialPosition,
    this.positionRequest = 0,
    this.loadChapter,
    this.annotations = const [],
    this.onAnnotate,
    this.onPreviewLayout,
    this.verticalDirection = FlowReadingDirection.automatic,
    this.onSelectionChanged,
    required this.onPositionChanged,
    required this.onChapterSelected,
    this.onChapterBoundary,
    this.onLinkSelected,
    required this.preferences,
    this.renderer = PageCurlRenderer.mesh,
    this.previewOnly = false,
    this.snapshotController,
    this.captureChapterPage,
    required this.onPaginationChanged,
  });
  final FlowReadingDirection verticalDirection;
  final ValueChanged<EpubLayoutPreview>? onPreviewLayout;
  final FlowReadingSession session;
  final TextOffsetLocator initialPosition;
  final int positionRequest;
  final Future<FlowChapter> Function(int)? loadChapter;
  final List<ReadingHighlight> annotations;
  final Future<void> Function(ReadingLocator, String, bool)? onAnnotate;
  final ValueChanged<bool>? onSelectionChanged;
  final ValueChanged<TextOffsetLocator> onPositionChanged;
  final ValueChanged<int> onChapterSelected;
  final void Function(int chapter, bool fromEnd)? onChapterBoundary;
  final ValueChanged<FlowLinkTarget>? onLinkSelected;
  final TextReadingPreferences preferences;
  final PageCurlRenderer renderer;
  final bool previewOnly;
  final FlowPageSnapshotController? snapshotController;
  final Future<ui.Image?> Function(int)? captureChapterPage;
  final ValueChanged<FlowPagination> onPaginationChanged;
  @override
  State<FlowBookSelectionView> createState() => _FlowBookSelectionViewState();
}

class _FlowBookSelectionViewState extends State<FlowBookSelectionView> {
  FlowBookSelectionBand? _band;
  FlowBookSelectionBand? _annotationBand;
  List<ReadingHighlight>? _annotationSource;
  List<ReadingHighlight> _projectedAnnotations = const [];

  List<ReadingHighlight> _annotations(FlowBookSelectionBand band) {
    if (!identical(_annotationBand, band) ||
        !identical(_annotationSource, widget.annotations)) {
      _annotationBand = band;
      _annotationSource = widget.annotations;
      _projectedAnnotations = band.annotations(widget.annotations);
    }
    return _projectedAnnotations;
  }

  late TextOffsetLocator _sourcePosition = widget.initialPosition;
  TextOffsetLocator? _virtualPosition;
  FlowSelectionBoundaryRequest? _expansion;
  late final _key = 'flow-selection:${identityHashCode(this)}';
  int _generation = 0;
  int _revision = 0;
  int _request = 0;
  int _shiftEpoch = 0;
  ({int epoch, int delta})? _shift;
  ({int chapter, int window, bool whole})? _normalBand;
  bool _selecting = false;
  bool _selectAllPending = false;
  bool _pointerDown = false;
  bool _scrolling = false;
  bool _loading = false;
  bool _explicitLoad = false;
  Object? _error;
  Object? _lastLoadError;
  VoidCallback? _readyBand;
  Future<void>? _initialLoad;

  // 显式跳转期间旧窗口仍可见，但不能用它的测量或拖选覆盖目标。普通滚动换窗继续跟踪。
  bool get _jumping => _loading && _explicitLoad;

  FlowChapterWindowReader? get _windows =>
      widget.session is FlowChapterWindowReader
      ? widget.session as FlowChapterWindowReader
      : null;
  Future<FlowChapter> _full(int chapter) =>
      (widget.loadChapter ?? widget.session.loadChapter)(chapter);

  @override
  void initState() {
    super.initState();
    widget.snapshotController?.prepare = _prepare;
    widget.snapshotController?.prepareBoundary = _prepareBoundary;
    if (!widget.previewOnly) {
      _initialLoad = _load(_sourcePosition, explicit: true);
    }
  }

  @override
  void didUpdateWidget(covariant FlowBookSelectionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 不同版式使用不同的视口，重建时从最近的真实原文位置重新投影。
    if ((oldWidget.preferences.plainTextVertical !=
                widget.preferences.plainTextVertical ||
            oldWidget.preferences.epubWritingMode !=
                widget.preferences.epubWritingMode ||
            oldWidget.preferences.epubPageLayout !=
                widget.preferences.epubPageLayout) &&
        _band != null) {
      _virtualPosition = _project(_band!, _sourcePosition);
      _selectionChanged(false);
    }
    if (oldWidget.snapshotController != widget.snapshotController) {
      oldWidget.snapshotController?.prepare = null;
      oldWidget.snapshotController?.prepareBoundary = null;
      widget.snapshotController?.prepare = _prepare;
      widget.snapshotController?.prepareBoundary = _prepareBoundary;
    }
    if (oldWidget.session == widget.session &&
        oldWidget.positionRequest == widget.positionRequest &&
        oldWidget.previewOnly &&
        !widget.previewOnly &&
        _band != null) {
      _sourcePosition = widget.initialPosition;
      _virtualPosition = _project(_band!, _sourcePosition);
      _request++;
    } else if (oldWidget.session != widget.session ||
        oldWidget.positionRequest != widget.positionRequest ||
        oldWidget.previewOnly != widget.previewOnly) {
      _expansion?.cancel();
      _selecting = false;
      _selectAllPending = false;
      _loading = false;
      _initialLoad = null;
      _pointerDown = false;
      _scrolling = false;
      _generation++;
      // 有旧正文时将位置与新窗口一起提交；读取失败后仍可在原章翻页。
      if (_band == null || widget.previewOnly) {
        _sourcePosition = widget.initialPosition;
      }
      if (!widget.previewOnly) {
        _initialLoad = _load(widget.initialPosition, explicit: true);
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _expansion?.cancel();
    widget.snapshotController?.prepare = null;
    widget.snapshotController?.prepareBoundary = null;
    super.dispose();
  }

  Future<void> _prepare() async {
    if (_band == null || _error != null) {
      if (!_loading) _initialLoad = _load(_sourcePosition, explicit: true);
    }
    await _initialLoad;
    if (_lastLoadError case final error?) throw error;
  }

  Future<void> _prepareBoundary(bool fromEnd) async {
    await _load(
      TextOffsetLocator(
        chapterIndex: widget.initialPosition.chapterIndex,
        offset: fromEnd ? 1 << 31 : 0,
      ),
      explicit: true,
    );
    if (_lastLoadError case final error?) throw error;
    await WidgetsBinding.instance.endOfFrame;
  }

  TextOffsetLocator _project(
    FlowBookSelectionBand band,
    TextOffsetLocator source,
  ) {
    final range = source.textRange;
    if (range != null) {
      var cursor = band.start;
      for (final part in band.parts) {
        if (part.index.validate(range) == TextRangeStatus.resolved &&
            range.start >= part.index.start &&
            (range.start < part.index.end ||
                identical(part, band.parts.last))) {
          final at = cursor + range.start - part.index.start;
          return TextOffsetLocator(
            chapterIndex: band.content.index,
            offset: source.offset,
            chapterId: band.key,
            textRange: TextRange(
              chapterKey: band.key,
              revision: band.revision,
              start: at,
              end: at + range.end - range.start,
            ),
          );
        }
        cursor += part.index.end - part.index.start;
      }
      // 无法证明旧范围时沿用失效范围，让视口显示定位不可用，禁止猜测位置并覆盖存档。
      return source;
    }
    return TextOffsetLocator(
      chapterIndex: band.content.index,
      offset: source.offset,
      paragraphIndex: source.paragraphIndex,
      characterOffset: source.characterOffset,
      chapterId: band.key,
    );
  }

  Future<void> _load(
    TextOffsetLocator position, {
    bool explicit = false,
    bool whole = false,
  }) async {
    _expansion?.cancel();
    final generation = ++_generation;
    final session = widget.session;
    final chapter = position.chapterIndex;
    _readyBand = null;
    _loading = true;
    _explicitLoad = explicit;
    _lastLoadError = null;
    try {
      final directory = _windows?.chapterWindows(chapter);
      final legacyPixels =
          position.textRange == null &&
          position.offset > 0 &&
          position.offset < 1 << 31;
      final full = whole || directory == null || legacyPixels;
      final parts = <FlowBookSelectionPart>[];
      var center = 0;
      if (full) {
        final content = await _full(chapter);
        if (content.index != chapter ||
            content.sourceKey != session.document.chapters[chapter].sourceKey) {
          throw const FormatException('Chapter identity changed');
        }
        parts.add(
          FlowBookSelectionPart(
            content: content,
            index: FlowTextIndex(content),
          ),
        );
      } else {
        final range = position.textRange;
        center =
            range != null &&
                range.chapterKey == directory.chapterKey &&
                range.revision == directory.revision &&
                range.version == 1 &&
                range.start <= directory.characterCount
            ? directory.windowAt(range.start)
            : position.offset >= 1 << 31
            ? directory.ends.length - 1
            : 0;
        final first = widget.previewOnly ? center : math.max(0, center - 1);
        final last = widget.previewOnly
            ? center
            : math.min(directory.ends.length - 1, center + 1);
        for (var window = first; window <= last; window++) {
          final content = await _windows!.loadWindow(chapter, window);
          if (!mounted || generation != _generation) return;
          parts.add(
            FlowBookSelectionPart.fromWindow(
              loaded: content,
              directory: directory,
              header: session.document.chapters[chapter],
              window: window,
            ),
          );
        }
      }
      if (!mounted ||
          generation != _generation ||
          !identical(session, widget.session)) {
        return;
      }
      final band = FlowBookSelectionBand(
        key: _key,
        revision: '${++_revision}',
        parts: parts,
        start: parts.first.index.start,
      );
      void apply() {
        if (!mounted || generation != _generation) return;
        setState(() {
          _band = band;
          _sourcePosition = position;
          _virtualPosition = _project(band, position);
          _normalBand = (chapter: chapter, window: center, whole: full);
          _shift = null;
          _request++;
          _loading = false;
          _error = null;
        });
      }

      if (!explicit && !whole && (_pointerDown || _scrolling || _selecting)) {
        _readyBand = apply;
      } else {
        apply();
      }
    } catch (error) {
      if (!mounted || generation != _generation) return;
      _loading = false;
      _lastLoadError = error;
      if (_band == null) {
        setState(() => _error = error);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)
                  .unableToLoadChapter(error.toString()),
            ),
            action: SnackBarAction(
              label: AppLocalizations.of(context).retry,
              onPressed: () =>
                  unawaited(_load(position, explicit: true, whole: whole)),
            ),
          ),
        );
      }
    }
  }

  void _selectionChanged(bool selected) {
    if (_selectAllPending) {
      if (!selected || _loading) return;
      _selectAllPending = false;
    }
    if (_selecting == selected) return;
    _selecting = selected;
    widget.onSelectionChanged?.call(selected);
    if (!selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _rebalance());
    }
  }

  void _rebalance() {
    if (!mounted || _selecting || _pointerDown || _scrolling) return;
    final ready = _readyBand;
    if (ready != null) {
      _readyBand = null;
      ready();
    }
    if (_loading || _normalBand?.whole == true) return;
    final chapter = _sourcePosition.chapterIndex;
    final directory = _windows?.chapterWindows(chapter);
    final range = _sourcePosition.textRange;
    final center =
        directory != null &&
            range != null &&
            range.start <= directory.characterCount
        ? directory.windowAt(range.start)
        : 0;
    final normal = _normalBand;
    if (normal == null ||
        normal.chapter != chapter ||
        normal.window != center) {
      unawaited(_load(_sourcePosition));
    }
  }

  Future<bool> _expand(FlowSelectionBoundaryRequest request) async {
    final band = _band;
    if (band == null ||
        _jumping ||
        widget.previewOnly ||
        !request.isActive ||
        _expansion != null ||
        band.index.validate(request.range) != TextRangeStatus.resolved ||
        request.range.start < band.start ||
        request.range.end > band.index.end) {
      return false;
    }
    final generation = ++_generation;
    _readyBand = null;
    _expansion = request;
    try {
      final next = await band.expand(
        widget.session,
        request.direction,
        isActive: () =>
            mounted && generation == _generation && request.isActive,
        loadChapter: _full,
      );
      if (next == null ||
          !mounted ||
          generation != _generation ||
          !request.isActive) {
        return false;
      }
      request.commitCoordinates(shift: next.coordinateShift);
      setState(() {
        _band = next.band;
        final position = _virtualPosition;
        final range = position?.textRange;
        if (position != null && range != null && next.coordinateShift != 0) {
          _virtualPosition = TextOffsetLocator(
            chapterIndex: position.chapterIndex,
            offset: position.offset,
            chapterId: position.chapterId,
            paragraphIndex: position.paragraphIndex,
            characterOffset: position.characterOffset,
            textRange: TextRange(
              chapterKey: range.chapterKey,
              revision: range.revision,
              start: range.start + next.coordinateShift,
              end: range.end + next.coordinateShift,
            ),
          );
        }
        _normalBand = null;
        _loading = false;
        if (next.coordinateShift != 0) {
          _shift = (epoch: ++_shiftEpoch, delta: next.coordinateShift);
        }
      });
      return true;
    } catch (error) {
      if (mounted && generation == _generation && request.isActive) {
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
      if (identical(_expansion, request)) _expansion = null;
    }
  }

  void _boundary(int direction) {
    final band = _band;
    if (band == null) return;
    _selectionChanged(false);
    final edge = direction < 0 ? band.parts.first : band.parts.last;
    final directory = _windows?.chapterWindows(edge.content.index);
    final offset = direction < 0 ? edge.index.start : edge.index.end;
    if (directory != null &&
        (direction < 0 ? offset > 0 : offset < directory.characterCount)) {
      final target = direction < 0 ? offset - 1 : offset;
      unawaited(
        _load(
          TextOffsetLocator(
            chapterIndex: edge.content.index,
            offset: 0,
            chapterId: directory.chapterKey,
            textRange: TextRange(
              chapterKey: directory.chapterKey,
              revision: directory.revision,
              start: target,
              end: target,
            ),
          ),
          explicit: true,
        ),
      );
    } else {
      final chapter = edge.content.index + direction;
      if (chapter >= 0 && chapter < widget.session.document.chapters.length) {
        final boundary = widget.onChapterBoundary;
        if (boundary != null) {
          boundary(chapter, direction < 0);
        } else {
          widget.onChapterSelected(chapter);
        }
      }
    }
  }

  Future<FlowPagePreview?> _prepareTurn(int direction) async {
    final band = _band;
    if (band == null) return null;
    final generation = _generation;
    final next = await band.expand(
      widget.session,
      direction,
      isActive: () => mounted && generation == _generation,
      loadChapter: _full,
    );
    if (next == null || !mounted || generation != _generation) return null;
    final part = direction < 0 ? next.band.parts.first : next.band.parts.last;
    return (onReady) => FlowChapterRenderer(
      chapter: part.content,
      windowTextIndex: part.index,
      showChapterTitle: part.index.start == 0,
      previewOnly: true,
      initialPosition: TextOffsetLocator(
        chapterIndex: part.content.index,
        offset: direction < 0 ? 1 << 31 : 0,
      ),
      preferences: widget.preferences,
      renderer: widget.renderer,
      onPositionChanged: (_) {},
      onChapterSelected: (_) {},
      onPaginationChanged: (_) => onReady(),
    );
  }

  void _positionChanged(FlowBookSelectionBand band, TextOffsetLocator value) {
    if (!identical(_band, band) || _jumping) return;
    final range = value.textRange;
    if (range == null ||
        range.chapterKey != band.key ||
        range.revision != band.revision) {
      return;
    }
    _sourcePosition = band.position(range.start, endOffset: range.end);
    if (band.parts.length == 1 &&
        _allowsFixed(
          band.parts.single.content,
          widget.preferences.epubPageLayout,
        )) {
      // 固定页旋转或切换单双页重建时，保留最近一次点选的范围。
      _virtualPosition = value;
    }
    widget.onPositionChanged(_sourcePosition);
    if (widget.preferences.mode != TextReadingMode.scroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _rebalance());
    }
  }

  void _pagination(FlowBookSelectionBand band, FlowPagination value) {
    if (!identical(_band, band) || _jumping) return;
    final source = _sourcePosition;
    final part = band.parts.firstWhere(
      (p) => p.content.index == source.chapterIndex,
    );
    final length = math.max(1, band.index.text.length);
    final count = math.max(
      1,
      (value.pageCount * part.index.chapterLength / length).ceil(),
    );
    final sameChapter = band.parts.every(
      (p) => p.content.index == part.content.index,
    );
    final preceding = (band.parts.first.index.start * value.pageCount / length)
        .round();
    final page = sameChapter
        ? (preceding + value.pageIndex).clamp(0, count - 1)
        : ((source.textRange?.start ?? 0) /
                  math.max(1, part.index.chapterLength) *
                  count)
              .floor()
              .clamp(0, count - 1);
    widget.onPaginationChanged(
      FlowPagination(
        fixedLayout: value.fixedLayout,
        fixedPartner: value.fixedPartner,
        verticalRightToLeft: value.verticalRightToLeft,
        isEstimated:
            band.parts.first.index.start != 0 ||
            band.parts.last.index.end != part.index.chapterLength ||
            !sameChapter,
        pageIndex: page,
        pageCount: count,
        progression: sameChapter && value.progression != null
            ? ((band.parts.first.index.start + length * value.progression!) /
                      math.max(1, part.index.chapterLength))
                  .clamp(0, 1)
            : (source.textRange?.start ?? 0) /
                  math.max(1, part.index.chapterLength),
        canGoBack: value.canGoBack,
        canGoForward: value.canGoForward,
        onPreviousPage: value.onPreviousPage,
        onNextPage: value.onNextPage,
        scrollBy: value.scrollBy,
        onPageSelected: (page) {
          _selectionChanged(false);
          if (sameChapter &&
              band.parts.first.index.start == 0 &&
              band.parts.last.index.end == part.index.chapterLength) {
            value.onPageSelected(page);
            return;
          }
          final offset = (page / count * part.index.chapterLength)
              .round()
              .clamp(0, part.index.chapterLength);
          unawaited(
            _load(
              TextOffsetLocator(
                chapterIndex: part.content.index,
                offset: 0,
                chapterId: part.index.chapterKey,
                textRange: TextRange(
                  chapterKey: part.index.chapterKey,
                  revision: part.index.revision,
                  start: offset,
                  end: offset,
                ),
              ),
              explicit: true,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final band = _band;
    if (band == null) {
      if (widget.previewOnly && _initialLoad == null) {
        return const SizedBox.expand();
      }
      if (_error == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return Center(
        child: TextButton(
          onPressed: () {
            _initialLoad = _load(_sourcePosition, explicit: true);
          },
          child: Text(AppLocalizations.of(context).retry),
        ),
      );
    }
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
          fixedSession: widget.session,
          chapter: band.contentParts.length == 1
              ? band.contentParts.single
              : band.content,
          contentParts: band.contentParts,
          verticalDirection: widget.verticalDirection,
          onPreviewLayout: widget.onPreviewLayout,
          windowTextIndex: band.index,
          showChapterTitle: band.parts.first.index.start == 0,
          selectionCoordinateShift: _shift,
          initialPosition: _virtualPosition!,
          positionRequest: _request,
          annotations: _annotations(band),
          renderer: widget.renderer,
          preferences: widget.preferences,
          previewOnly: widget.previewOnly,
          snapshotController: widget.snapshotController,
          captureChapterPage: widget.captureChapterPage,
          prepareWindowBoundary: _prepareTurn,
          onSelectionBoundary: widget.previewOnly ? null : _expand,
          onSelectionChanged: _selectionChanged,
          onSelectAll: () async {
            final wasSelecting = _selecting;
            _selectionChanged(true);
            _selectAllPending = true;
            final chapter = _sourcePosition.chapterIndex;
            await _load(_sourcePosition, explicit: true, whole: true);
            if (!mounted ||
                _lastLoadError != null ||
                _normalBand?.whole != true ||
                _normalBand?.chapter != chapter) {
              _selectAllPending = false;
              _selectionChanged(wasSelecting);
              throw StateError('Unable to load full chapter selection');
            }
          },
          onAnnotate: (locator, quote, note) async {
            if (!identical(_band, band) || locator.textRange == null) return;
            final selected = band.selection(locator.textRange!, quote);
            if (selected == null) {
              throw StateError('Selection source range is unavailable');
            }
            await widget.onAnnotate?.call(
              selected.locator,
              selected.quote,
              note,
            );
          },
          onPositionChanged: (value) => _positionChanged(band, value),
          onChapterSelected: widget.onChapterSelected,
          onLinkSelected: widget.onLinkSelected,
          onPreviousChapter:
              band.parts.first.content.index > 0 ||
                  band.parts.first.index.start > 0
              ? () => _boundary(-1)
              : null,
          onNextChapter:
              band.parts.last.content.index <
                      widget.session.document.chapters.length - 1 ||
                  band.parts.last.index.end <
                      band.parts.last.index.chapterLength
              ? () => _boundary(1)
              : null,
          onPaginationChanged: (value) => _pagination(band, value),
        ),
      ),
    );
  }
}
