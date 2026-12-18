part of 'flow_reader_page.dart';

/// 分列仅决定显示范围。进度和选区通过当前正文索引写回，跨章阅读时由正文带还原来源。
class _FlowVerticalReader extends StatefulWidget {
  const _FlowVerticalReader({
    required super.key,
    required this.layout,
    required this.index,
    required this.reader,
  });

  final VerticalTextPreview layout;
  final FlowTextIndex index;
  final FlowChapterRenderer reader;

  @override
  State<_FlowVerticalReader> createState() => _FlowVerticalReaderState();
}

class _FlowVerticalReaderState extends State<_FlowVerticalReader> {
  FlowChapterRenderer get reader => widget.reader;
  bool get _paged => reader.preferences.mode != TextReadingMode.scroll;
  bool get _rtl => switch (reader.verticalDirection) {
    FlowReadingDirection.automatic => widget.layout.rightToLeft,
    FlowReadingDirection.leftToRight => false,
    FlowReadingDirection.rightToLeft => true,
  };

  final _dictionary = FlowDictionary();
  String? _dictionaryMessage;
  TextRange? _first;
  TextRange? _selection;
  late int _anchor =
      reader.initialPosition.textRange?.start ??
      (reader.initialPosition.offset >= 1 << 31 ? widget.index.end : 0);
  Object? _geometry;
  ScrollController? _controller;
  int _page = 0;
  int _count = 1;
  double _pitch = 1;
  double _step = 1;
  int _perPage = 1;
  List<int> _starts = const [];

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  TextOffsetLocator _locator(TextRange range) => TextOffsetLocator(
    chapterIndex: reader.chapter.index,
    chapterId: widget.index.chapterKey,
    offset: 0,
    textRange: range,
  );

  void _select(TextRange? first, TextRange? range) {
    ReaderTapRegion.consumeTap(context);
    final changed = (_first == null) != (first == null);
    setState(() {
      _first = first;
      _selection = range;
      _dictionaryMessage = null;
    });
    if (changed) {
      reader.onSelectionChanged?.call(first != null);
      PlaybackSelectionNotification(first != null).dispatch(context);
    }
  }

  void _hit(TextRange hit) {
    final first = _first;
    if (first == null) return;
    _select(
      first,
      widget.index.range(
        math.min(first.start, hit.start),
        math.max(first.end, hit.end),
      ),
    );
  }

  void _turn(int target) {
    if (!mounted || _controller?.hasClients != true) return;
    if (target < 0 || target >= _count) {
      if (_first == null) {
        (target < 0 ? reader.onPreviousChapter : reader.onNextChapter)?.call();
      }
      return;
    }
    final scroll = _controller!;
    final offset = math.min(target * _step, scroll.position.maxScrollExtent);
    if (offset == scroll.offset) {
      _publish();
    } else {
      scroll.jumpTo(offset);
    }
  }

  ReaderScrollResult _scrollBy(double distance) {
    if (!mounted || _controller?.hasClients != true || _first != null) {
      return ReaderScrollResult.waiting;
    }
    final scroll = _controller!;
    if (scroll.position.extentAfter == 0) {
      if (reader.onNextChapter == null) return ReaderScrollResult.end;
      reader.onNextChapter!();
      return ReaderScrollResult.moved;
    }
    scroll.jumpTo(
      math.min(scroll.offset + distance, scroll.position.maxScrollExtent),
    );
    return ReaderScrollResult.moved;
  }

  void _publish() {
    if (!mounted || reader.previewOnly) return;
    reader.onPositionChanged(_locator(widget.index.range(_anchor, _anchor)));
    reader.onPaginationChanged?.call(
      FlowPagination(
        verticalRightToLeft: _rtl,
        pageIndex: _page,
        pageCount: _count,
        progression: (_page + 1) / _count,
        canGoBack: _page > 0 || reader.onPreviousChapter != null,
        canGoForward: _page + 1 < _count || reader.onNextChapter != null,
        onPreviousPage: () => _turn(_page - 1),
        onNextPage: () => _turn(_page + 1),
        onPageSelected: (page) => _turn(page.clamp(0, _count - 1)),
        scrollBy: _paged ? null : _scrollBy,
      ),
    );
  }

  void _moved() {
    final scroll = _controller!;
    if (!scroll.hasClients || !scroll.position.hasContentDimensions) return;
    final page = scroll.position.extentAfter == 0
        ? _count - 1
        : (_paged
                  ? (scroll.offset / _step).round()
                  : (scroll.offset / _step).floor())
              .clamp(0, _count - 1);
    final column = _paged
        ? page * _perPage
        : (scroll.offset / _pitch).round().clamp(0, _starts.length - 1);
    if (_page == page && (_paged || _anchor == _starts[column])) return;
    _page = page;
    _anchor = _starts[column];
    _publish();
  }

  Widget _columns(
    List<int> starts,
    double pitch,
    Widget Function(int) columnAt,
  ) => LayoutBuilder(
    builder: (context, box) {
      final width = math.max(1.0, box.maxWidth);
      final geometry = (
        width,
        box.maxHeight,
        pitch,
        _textLayoutKey(reader.preferences),
        reader.verticalDirection,
        starts.length,
        MediaQuery.textScalerOf(context),
        Localizations.localeOf(context),
        Theme.of(context).textTheme,
      );
      if (geometry != _geometry) {
        _geometry = geometry;
        _starts = starts;
        _pitch = pitch;
        _perPage = math.max(1, (width / pitch).floor());
        _step = _paged ? width : _perPage * pitch;
        final last = math.max(0.0, starts.length * pitch - width);
        _count = _paged
            ? (starts.length / _perPage).ceil()
            : 1 + (last / _step).ceil();
        final column = math.max(
          0,
          starts.lastIndexWhere((start) => start <= _anchor),
        );
        _page = column ~/ _perPage;
        final offset = _paged ? _page * width : math.min(last, column * pitch);
        if (!_paged && offset == last) _page = _count - 1;
        if (_anchor == widget.index.end &&
            reader.initialPosition.textRange == null) {
          _anchor =
              starts[_paged ? _page * _perPage : (offset / pitch).floor()];
        }
        final old = _controller;
        old?.removeListener(_moved);
        final next = ScrollController(
          initialScrollOffset: offset,
          keepScrollOffset: false,
        )..addListener(_moved);
        _controller = next;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          old?.dispose();
          if (mounted && identical(next, _controller)) _publish();
        });
      }
      return ListView.builder(
        key: ObjectKey(_controller),
        controller: _controller,
        scrollDirection: Axis.horizontal,
        reverse: _paged ? _rtl : widget.layout.rightToLeft,
        physics: _first != null
            ? const NeverScrollableScrollPhysics()
            : _paged
            ? const PageScrollPhysics()
            : null,
        itemExtent: _paged ? width : pitch,
        itemCount: _paged ? _count : starts.length,
        itemBuilder: (_, i) {
          if (!_paged) return columnAt(i);
          return Stack(
            children: [
              for (
                int j = 0;
                j < _perPage && i * _perPage + j < starts.length;
                j++
              )
                Positioned(
                  top: 0,
                  bottom: 0,
                  width: pitch,
                  right: widget.layout.rightToLeft ? j * pitch : null,
                  left: widget.layout.rightToLeft ? null : j * pitch,
                  child: columnAt(i * _perPage + j),
                ),
            ],
          );
        },
      );
    },
  );

  Widget _actions(TextRange range) {
    final strings = AppLocalizations.of(context);
    final quote = widget.index.textFor(range)!;
    void close() => _select(null, null);
    void annotate(bool note) {
      close();
      unawaited(reader.onAnnotate!(_locator(range), quote, note));
    }

    return Listener(
      onPointerDown: (_) => ReaderTapRegion.consumePointerDown(context),
      child: Material(
        elevation: 4,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: strings.cancel,
                onPressed: close,
                icon: const Icon(Icons.close),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).copyButtonLabel,
                onPressed: () {
                  unawaited(Clipboard.setData(ClipboardData(text: quote)));
                  close();
                },
                icon: const Icon(Icons.copy),
              ),
              if (reader.onAnnotate != null) ...[
                IconButton(
                  tooltip: strings.highlightSelection,
                  onPressed: () => annotate(false),
                  icon: const Icon(Icons.border_color),
                ),
                IconButton(
                  tooltip: strings.addNote,
                  onPressed: () => annotate(true),
                  icon: const Icon(Icons.note_add_outlined),
                ),
              ],
              if (_dictionary.supported)
                IconButton(
                  tooltip: strings.lookupSelection,
                  onPressed: () => _dictionary.lookup(
                    context,
                    quote,
                    () => _selection == range,
                    onMessage: (message) =>
                        setState(() => _dictionaryMessage = message),
                  ),
                  icon: const Icon(Icons.menu_book_outlined),
                ),
              IconButton(
                tooltip: strings.previousPage,
                onPressed: () => _turn(_page - 1),
                icon: Icon(_rtl ? Icons.chevron_right : Icons.chevron_left),
              ),
              IconButton(
                tooltip: strings.nextPage,
                onPressed: () => _turn(_page + 1),
                icon: Icon(_rtl ? Icons.chevron_left : Icons.chevron_right),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = reader.preferences;
    final highlights = [
      for (final annotation in reader.annotations)
        for (final segment in annotation.locator.textSegments)
          if (segment.textRange case final range?)
            if (widget.index.validate(range) == TextRangeStatus.resolved)
              (range, annotationColor(annotation.color).withValues(alpha: .45)),
    ];
    return Stack(
      key: const Key('epub-vertical-reader'),
      fit: StackFit.expand,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            prefs.horizontalPadding,
            prefs.topPadding,
            prefs.horizontalPadding,
            // 选区工具栏不遮挡列尾，长按时也不重新分列。
            math.max(prefs.bottomPadding, kMinInteractiveDimension),
          ),
          child: DefaultTextStyle.merge(
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: _foregroundColor(prefs.appearance)),
            child: widget.layout.buildColumns(
              _hit,
              fontSize: prefs.fontSize,
              onStart: (hit) =>
                  _select(hit, widget.index.range(hit.start, hit.end)),
              selection: _selection,
              highlight: (start, end) {
                for (final (range, color) in highlights) {
                  if (start < range.end && end > range.start) return color;
                }
                return null;
              },
              bodyBuilder: _columns,
            ),
          ),
        ),
        if (_selection case final range?)
          Align(
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 查词提示随选区清除，不能像底部 SnackBar 一样挡住取消和重选。
                if (_dictionaryMessage case final message?)
                  Flexible(
                    child: Material(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(8),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(message),
                        ),
                      ),
                    ),
                  ),
                _actions(range),
              ],
            ),
          ),
      ],
    );
  }
}
