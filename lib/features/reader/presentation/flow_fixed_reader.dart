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
  late final Widget page = widget.layout.buildPage(
    _hit,
    onAmbiguous: _preview,
    onFailure: () {
      if (mounted) widget.onFailure();
    },
  );
  final neighbors = <int, Future<FixedPageLayout?>>{};
  ScrollController? controller;
  FixedSpreadPartner? partner;
  Widget? spread;
  double drag = 0;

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
        });
        _publish();
      },
    );
    setState(() {
      partner = other;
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
          if (mounted) _turn(-1)?.call();
        },
        onNextPage: () {
          if (mounted) _turn(1)?.call();
        },
        onPageSelected: (_) {
          if (mounted) _publish();
        },
        scrollBy: scroll ? _scrollBy : null,
      ),
    );
  }

  ReaderScrollResult _scrollBy(double distance) {
    final c = controller;
    if (!mounted || c == null || !c.hasClients) {
      return ReaderScrollResult.waiting;
    }
    if (c.position.extentAfter == 0) return ReaderScrollResult.end;
    c.jumpTo(math.min(c.position.maxScrollExtent, c.offset + distance));
    return ReaderScrollResult.moved;
  }

  // 仅驻留当前页和相邻两页。滚动停止后才交接章节，预读不会写入进度。
  Widget _strip(double height) {
    controller ??= ScrollController(
      initialScrollOffset: leading * height,
      keepScrollOffset: false,
    );
    return NotificationListener<ScrollEndNotification>(
      onNotification: (event) {
        if (event.depth != 0 || height <= 0) return false;
        final delta = (event.metrics.pixels / height).round() - leading;
        if (delta != 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _turn(delta.sign)?.call();
          });
        }
        return false;
      },
      child: ListView.builder(
        controller: controller,
        itemExtent: height,
        itemCount: leading + 1 + (reader.onNextChapter == null ? 0 : 1),
        itemBuilder: (context, slot) {
          if (slot == leading) return page;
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
  Widget build(BuildContext context) => ColoredBox(
    key: const Key('epub-fixed-reader'),
    color: _backgroundColor(reader.preferences.appearance),
    child: GestureDetector(
      onLongPress: _preview,
      behavior: HitTestBehavior.opaque,
      child: scroll
          ? LayoutBuilder(
              builder: (_, constraints) => _strip(constraints.maxHeight),
            )
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (_) => drag = 0,
              onHorizontalDragUpdate: (details) => drag += details.delta.dx,
              onHorizontalDragEnd: (details) {
                final speed = details.primaryVelocity ?? 0;
                if (drag.abs() < 32 && speed.abs() < 400) return;
                final forward = (speed.abs() >= 400 ? speed : drag) < 0;
                _turn(forward != reader.preferences.rightToLeft ? 1 : -1)
                    ?.call();
              },
              child: spread ?? page,
            ),
    ),
  );
}
