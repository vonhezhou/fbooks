import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fbooks/features/reader/presentation/flow_selection_boundary.dart';
import 'package:fbooks/features/reader/presentation/reader_assistance.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:fbooks/features/reader/presentation/annotation_colors.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/features/reader/presentation/flow_spread_selection.dart';
import 'package:fbooks/features/reader/presentation/flow_text_decoration.dart';
import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_painter.dart';

import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// 双页模式下左右各有一份完整正文，只有落在对应裁剪区域的控件需要解码。
class FlowMediaViewport extends InheritedWidget {
  const FlowMediaViewport({
    super.key,
    required this.bounds,
    this.pageHeight,
    required this.scroll,
    required super.child,
  });

  final Rect? Function() bounds;
  final double? pageHeight;
  final ScrollController? scroll;

  @override
  bool updateShouldNotify(FlowMediaViewport oldWidget) => true;
}

/// 分页时将图片和图注视为整体，仍向下遍历图注以建立正文坐标。
class FlowFigureBoundary extends SingleChildRenderObjectWidget {
  const FlowFigureBoundary({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFlowFigure();
}

class _RenderFlowFigure extends RenderProxyBox {}

bool _curlPipelineWarming = false;

typedef FlowPagePreview = Widget Function(VoidCallback onReady);

// 只在同一阅读器的已布局章节之间交接页图，不暴露像素偏移作为持久化位置。
class FlowPageSnapshotController {
  _FlowContentViewportState? _state;
  Completer<void> _ready = Completer<void>();
  Future<void> Function()? prepare;
  Future<void> Function(bool fromEnd)? prepareBoundary;

  /// 已装配视口的即时逻辑页码。
  ///
  /// 分页通知可能在帧后才送达；尚未布局或已卸载时返回 `null`。
  /// 此值不表示页面已经绘制，也不是可持久化的阅读位置。
  int? get currentPageIndex {
    final state = _state;
    return state != null && state.mounted && state._ready ? state._page : null;
  }

  void _attach(_FlowContentViewportState state) {
    if (_state == null && _ready.isCompleted) _ready = Completer<void>();
    _state = state;
    if (state._ready && !_ready.isCompleted) _ready.complete();
  }

  void cancelPending() {
    _state = null;
    if (!_ready.isCompleted) _ready.complete();
  }

  Future<ui.Image?> captureBoundary({required bool fromEnd}) async {
    if (prepareBoundary case final prepare?) {
      await prepare(fromEnd);
    } else {
      await prepare?.call();
    }
    await _ready.future;
    final state = _state;
    if (state == null || !state.mounted || !state._ready) return null;
    final page = state._spreadStart(fromEnd ? state._breaks.length - 2 : 0);
    state._showPage(page);
    await WidgetsBinding.instance.endOfFrame;
    if (_state != state || !state.mounted) return null;
    return state._capturePage(page);
  }
}

class FlowPagination {
  const FlowPagination({
    required this.pageIndex,
    required this.pageCount,
    required this.canGoBack,
    required this.canGoForward,
    required this.onPreviousPage,
    required this.onNextPage,
    required this.onPageSelected,
    this.fixedLayout = false,
    this.fixedPartner,
    this.verticalRightToLeft,
    this.isEstimated = false,
    this.progression,
    this.scrollBy,
  });

  final bool fixedLayout;
  final int? fixedPartner;
  final bool? verticalRightToLeft;
  final bool isEstimated;
  final int pageIndex;
  final int pageCount;
  // 当前章节已显示内容的比例，用于计算全书阅读进度。
  final double? progression;
  final ReaderScrollResult Function(double)? scrollBy;
  final bool canGoBack;
  final bool canGoForward;
  final VoidCallback onPreviousPage;
  final VoidCallback onNextPage;
  final ValueChanged<int> onPageSelected;
}

/// Paginates the laid-out content, preserving the same renderer in both modes.
class FlowContentViewport extends StatefulWidget {
  const FlowContentViewport({
    super.key,
    required this.position,
    this.positionRequest = 0,
    this.annotations = const [],
    this.onAnnotate,
    required this.mode,
    required this.onPositionChanged,
    required this.child,
    this.onPreviousChapter,
    this.onNextChapter,
    this.controlsBuilder,
    this.onPaginationChanged,
    this.pagePadding = EdgeInsets.zero,
    this.doublePage = false,
    this.rightToLeft = false,
    this.renderer = PageCurlRenderer.mesh,
    this.rightPageChild,
    this.paperColor = Colors.white,
    this.contentRevision = 0,
    this.prepareChapter,
    this.previewOnly = false,
    this.snapshotController,
    this.captureChapterPage,
    this.textIndex,
    this.onSelectionChanged,
    this.onSelectAll,
    this.onSelectionBoundary,
    this.selectionLayoutContext,
    this.selectionCoordinateShift,
    this.leadingNonContentParagraphs = 0,
    this.preserveSelectionWhitespace = false,
  });

  final TextOffsetLocator position;
  final int positionRequest;
  final List<ReadingHighlight> annotations;
  final void Function(TextRange range, bool withNote)? onAnnotate;
  final FlowTextIndex? textIndex;
  final ValueChanged<bool>? onSelectionChanged;
  final Future<void> Function()? onSelectAll;
  final Future<bool> Function(FlowSelectionBoundaryRequest)?
  onSelectionBoundary;
  final Object? selectionLayoutContext;

  /// 已提交的前补正文对临时选区和阅读锚点的坐标平移。
  final ({int epoch, int delta})? selectionCoordinateShift;
  final int leadingNonContentParagraphs;

  /// 直接语义正文保留空白字符；HTML 的 SelectableText 代理另有包装片段归并规则。
  final bool preserveSelectionWhitespace;
  final TextReadingMode mode;
  final bool doublePage;
  final bool rightToLeft;
  final PageCurlRenderer renderer;
  final ValueChanged<TextOffsetLocator> onPositionChanged;
  final VoidCallback? onPreviousChapter;
  final VoidCallback? onNextChapter;
  final Widget child;
  final Widget? rightPageChild;
  final EdgeInsets pagePadding;
  final Color paperColor;
  final Object contentRevision;
  final Future<FlowPagePreview?> Function(int direction)? prepareChapter;
  final bool previewOnly;
  final FlowPageSnapshotController? snapshotController;
  final Future<ui.Image?> Function(int direction)? captureChapterPage;
  final Widget Function(BuildContext context, FlowPagination pagination)?
  controlsBuilder;
  final ValueChanged<FlowPagination>? onPaginationChanged;

  @override
  State<FlowContentViewport> createState() => _FlowContentViewportState();
}

class _FlowContentViewportState extends State<FlowContentViewport> {
  final _contentKey = GlobalKey();
  final _selectionViewportKey = GlobalKey();
  final _rightSelectionViewportKey = GlobalKey();
  final _spreadViewportKey = GlobalKey();
  late final _spreadSelection = FlowSpreadSelectionDelegate(
    pageBounds: _spreadPageBounds,
  );
  final _scroll = ScrollController();
  late TextOffsetLocator _position = widget.position;
  List<double> _breaks = [0, 1];
  List<RenderParagraph> _paragraphs = [];
  List<String> _selectionTexts = [];
  List<int?> _textOffsets = [];
  TextRangeStatus _restoreStatus = TextRangeStatus.resolved;
  double _height = 1;
  int _page = 0;
  bool _measuring = false;
  bool _scheduled = false;
  bool _ready = false;
  bool _leadingScroll = false;
  int _revision = 0;
  int _selectionContext = 0;
  Size _pageSize = Size.zero;
  double? _appendViewportOffset;
  ({int character, double globalY})? _prependViewportAnchor;
  FlowPagePreview? _preview;
  Completer<void>? _previewReady;
  final _previewKey = GlobalKey();

  bool get _paged => widget.mode != TextReadingMode.scroll;
  bool get _doublePage => _paged && widget.doublePage;
  int get _pagesPerView => _doublePage ? 2 : 1;
  int _spreadStart(int page) => page ~/ _pagesPerView * _pagesPerView;
  RenderBox? get _content =>
      _contentKey.currentContext?.findRenderObject() as RenderBox?;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_scrolled);
    widget.snapshotController?._attach(this);
  }

  @override
  void didUpdateWidget(covariant FlowContentViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshotController != widget.snapshotController) {
      oldWidget.snapshotController?.cancelPending();
      widget.snapshotController?._attach(this);
    }
    final beforeIndex = oldWidget.textIndex;
    final afterIndex = widget.textIndex;
    final shift =
        widget.selectionCoordinateShift != oldWidget.selectionCoordinateShift
        ? widget.selectionCoordinateShift?.delta ?? 0
        : 0;
    final translating =
        shift > 0 &&
        oldWidget.positionRequest == widget.positionRequest &&
        oldWidget.selectionLayoutContext == widget.selectionLayoutContext &&
        beforeIndex != null &&
        afterIndex != null &&
        beforeIndex.chapterKey == afterIndex.chapterKey &&
        beforeIndex.revision == afterIndex.revision &&
        afterIndex.end >= beforeIndex.end + shift;
    final range = _position.textRange;
    if (translating && range != null) {
      _position = TextOffsetLocator(
        chapterIndex: _position.chapterIndex,
        chapterId: _position.chapterId,
        offset: _position.offset,
        textRange: TextRange(
          chapterKey: range.chapterKey,
          revision: range.revision,
          start: range.start + shift,
          end: range.end + shift,
          version: range.version,
        ),
      );
    }
    // 父组件重建时可能创建等值 locator；只有位置内容变化才是跳转请求。
    final navigating =
        !translating &&
        (oldWidget.positionRequest != widget.positionRequest ||
            (oldWidget.previewOnly && !widget.previewOnly) ||
            (!_samePosition(oldWidget.position, widget.position) &&
                !_samePosition(widget.position, _position)));
    if (navigating) {
      _leadingScroll = false;
      _appendViewportOffset = null;
      _prependViewportAnchor = null;
      _position = widget.position;
      _selectionContext++;
      _revision++;
      _clearPreview();
    }
    if (!identical(oldWidget.annotations, widget.annotations)) {
      _revision++;
      _clearPreview();
    }
    if (oldWidget.contentRevision != widget.contentRevision ||
        oldWidget.mode != widget.mode ||
        oldWidget.doublePage != widget.doublePage ||
        oldWidget.rightToLeft != widget.rightToLeft ||
        oldWidget.paperColor != widget.paperColor) {
      _leadingScroll = false;
      final before = oldWidget.textIndex;
      final after = widget.textIndex;
      _prependViewportAnchor = null;
      if (_ready && !_paged && translating) {
        final point = _selectionPosition(
          beforeIndex.start,
          true,
          leadingParagraphs: oldWidget.leadingNonContentParagraphs,
        );
        if (point != null) {
          _prependViewportAnchor = (
            character: beforeIndex.start + shift,
            globalY: point.dy,
          );
        }
      }
      if (_ready &&
          !_paged &&
          !navigating &&
          widget.onSelectionBoundary != null &&
          oldWidget.selectionLayoutContext == widget.selectionLayoutContext &&
          oldWidget.mode == widget.mode &&
          oldWidget.doublePage == widget.doublePage &&
          oldWidget.rightToLeft == widget.rightToLeft &&
          before != null &&
          after != null &&
          before.chapterKey == after.chapterKey &&
          before.revision == after.revision &&
          before.start > after.start &&
          before.end == after.end) {
        final point = _selectionPosition(
          before.start,
          true,
          leadingParagraphs: oldWidget.leadingNonContentParagraphs,
        );
        if (point != null) {
          _prependViewportAnchor = (character: before.start, globalY: point.dy);
        }
      }
      // 同一正文带只向末尾增长时，可见内容没有位移。保留精确视口偏移，
      // 避免 RTL 行末 locator 的光标亲和性把当前页恢复到相邻页。
      _appendViewportOffset =
          _ready &&
              !navigating &&
              !translating &&
              widget.onSelectionBoundary != null &&
              oldWidget.selectionLayoutContext ==
                  widget.selectionLayoutContext &&
              oldWidget.mode == widget.mode &&
              oldWidget.doublePage == widget.doublePage &&
              oldWidget.rightToLeft == widget.rightToLeft &&
              before != null &&
              after != null &&
              before.chapterKey == after.chapterKey &&
              before.revision == after.revision &&
              before.start == after.start &&
              before.end < after.end
          ? (_paged ? _breaks[_page] : _scroll.offset)
          : null;
      _revision++;
      _clearPreview();
    }
    _scheduleMeasure();
  }

  void _clearPreview() {
    _preview = null;
    final pending = _previewReady;
    _previewReady = null;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  @override
  void dispose() {
    _revision++;
    _clearPreview();
    widget.snapshotController?.cancelPending();
    _spreadSelection.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scheduleMeasure() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _measure();
    });
  }

  void _measure() {
    final content = _content;
    if (content == null ||
        !content.hasSize ||
        (!_paged && !_scroll.hasClients)) {
      return;
    }
    _measuring = true;
    final intervals = <({double top, double bottom})>[];
    _paragraphs = [];
    _selectionTexts = [];
    void visit(RenderObject object) {
      if (object is RenderBox &&
          (object is RenderFlowTextDecoration ||
              object is RenderSemanticsAnnotations &&
                  object.properties.image == true)) {
        // 图形及文字装饰保留分页尺寸，内部字形不进入正文坐标。
        if (object.hasSize) {
          final top = object.localToGlobal(Offset.zero, ancestor: content).dy;
          intervals.add((top: top, bottom: top + object.size.height));
        }
        return;
      }
      if (object is _RenderFlowFigure &&
          object.hasSize &&
          object.size.height <= _height) {
        final top = object.localToGlobal(Offset.zero, ancestor: content).dy;
        intervals.add((top: top, bottom: top + object.size.height));
      }
      if (object is RenderParagraph && object.hasSize) {
        final text = object.text.toPlainText();
        final hasText = text.replaceAll('￼', '').trim().isNotEmpty;
        // 纯空白不提供阅读锚点，但仍占 Selectable 的原始字符偏移。
        if (_paragraphs.length >= widget.leadingNonContentParagraphs &&
            (hasText ||
                widget.preserveSelectionWhitespace &&
                    object.registrar != null)) {
          _selectionTexts.add(text);
        }
        if (hasText) {
          _paragraphs.add(object);
        }
        final origin = object.localToGlobal(Offset.zero, ancestor: content);
        var textOffset = 0;
        void collect(InlineSpan span) {
          if (span is TextSpan) {
            final length = span.text?.length ?? 0;
            if (length > 0) {
              for (final box in object.getBoxesForSelection(
                TextSelection(
                  baseOffset: textOffset,
                  extentOffset: textOffset + length,
                ),
              )) {
                intervals.add((
                  top: origin.dy + box.top,
                  bottom: origin.dy + box.bottom,
                ));
              }
            }
            textOffset += length;
            for (final child in span.children ?? <InlineSpan>[]) {
              collect(child);
            }
          } else if (span is PlaceholderSpan) {
            textOffset++;
          }
        }

        collect(object.text);
      } else if (object is RenderImage && object.hasSize) {
        final top = object.localToGlobal(Offset.zero, ancestor: content).dy;
        intervals.add((top: top, bottom: top + object.size.height));
      }
      object.visitChildren(visit);
    }

    visit(content);
    intervals.sort((a, b) => a.top.compareTo(b.top));
    // Merge overlapping boxes (including bidi runs and adjacent table cells).
    final spans = <({double top, double bottom})>[];
    for (final interval in intervals) {
      if (spans.isNotEmpty && interval.top < spans.last.bottom - 0.01) {
        final previous = spans.removeLast();
        spans.add((
          top: previous.top,
          bottom: math.max(previous.bottom, interval.bottom),
        ));
      } else {
        spans.add(interval);
      }
    }
    // 末尾补窗只补充分页尾部；既有页首不能因最后一页变长而重新划分，
    // 否则松手时仍会发生页码／视口跳动。
    final breaks = _paged && _appendViewportOffset != null
        ? _breaks.sublist(0, _breaks.length - 1)
        : <double>[0];
    var cursor = 0;
    while (breaks.last + _height < content.size.height - 0.01) {
      final start = breaks.last;
      var end = start + _height;
      while (cursor < spans.length && spans[cursor].bottom <= end + 0.01) {
        cursor++;
      }
      // 只有当前页已有前文才在下一个块前断页，避免超高首块的小数像素
      // 顶部间隙被发布为空白页；超高块仍可在连续页中访问。
      if (cursor > 0 &&
          spans[cursor - 1].bottom > start + 0.01 &&
          cursor < spans.length &&
          spans[cursor].top < end &&
          spans[cursor].top > start + 0.01) {
        end = spans[cursor].top;
      }
      // Oversized indivisible content remains reachable on successive pages.
      breaks.add(end);
    }
    breaks.add(math.max(content.size.height, breaks.last + 1));
    if (_breaks.length != breaks.length ||
        Iterable.generate(breaks.length).any((i) => _breaks[i] != breaks[i])) {
      _revision++;
      _clearPreview();
    }
    _breaks = breaks;
    var offset = _position.offset.toDouble();
    var paragraphIndex = _position.paragraphIndex;
    var characterOffset = _position.characterOffset;
    final index = widget.textIndex;
    _textOffsets =
        index?.mapParagraphs([
          for (final paragraph in _paragraphs) paragraph.text.toPlainText(),
        ], leadingParagraphs: widget.leadingNonContentParagraphs) ??
        List.filled(_paragraphs.length, null);
    final range = _position.textRange;
    _restoreStatus = TextRangeStatus.resolved;
    if (range != null) {
      offset = 0;
      _restoreStatus = index?.validate(range) ?? TextRangeStatus.unmapped;
      paragraphIndex = null;
      if (_restoreStatus == TextRangeStatus.resolved) {
        for (var i = 0; i < _paragraphs.length; i++) {
          final start = _textOffsets[i];
          final text = _paragraphs[i].text.toPlainText();
          if (start == null) continue;
          final end = start + FlowTextIndex.normalize(text).length;
          if (range.start >= start &&
              (range.start < end ||
                  (range.start == end && end == index!.end))) {
            paragraphIndex = i;
            characterOffset = FlowTextIndex.paragraphOffset(
              text,
              range.start - start,
            );
            break;
          }
        }
        if (paragraphIndex == null && index!.text.isNotEmpty) {
          _restoreStatus = TextRangeStatus.unmapped;
        }
      }
    }
    if (paragraphIndex != null && paragraphIndex < _paragraphs.length) {
      final paragraph = _paragraphs[paragraphIndex];
      final character = characterOffset!.clamp(
        0,
        paragraph.text.toPlainText().length,
      );
      offset = paragraph
          .localToGlobal(
            paragraph.getOffsetForCaret(
              TextPosition(offset: character),
              Rect.zero,
            ),
            ancestor: content,
          )
          .dy;
      if (_paged) {
        offset +=
            paragraph.getFullHeightForCaret(TextPosition(offset: character)) /
            2;
      }
    }
    if (range != null && _restoreStatus == TextRangeStatus.resolved) {
      _position = TextOffsetLocator(
        chapterIndex: _position.chapterIndex,
        chapterId: _position.chapterId,
        offset: _position.offset,
        paragraphIndex: paragraphIndex,
        characterOffset: paragraphIndex == null ? null : characterOffset,
        textRange: range,
      );
    }
    // 标题和版式提示共用正文起点。原窗口重测时保留实际滚动位置，
    // 否则图片解码或预览路由切换会把提示滚到首段正文上方。
    final keepLeading =
        _leadingScroll && !_paged && _restoreStatus == TextRangeStatus.resolved;
    if (keepLeading) offset = _scroll.offset;
    offset = _appendViewportOffset ?? offset;
    final prepend = _prependViewportAnchor;
    _prependViewportAnchor = null;
    if (!_paged && prepend != null && _scroll.hasClients) {
      final point = _selectionPosition(prepend.character, true);
      if (point != null) {
        // 前方新增正文只平移原有内容；按同一真实字形补偿新增高度，
        // 不用 RTL 行末光标恢复，保留松手时视口内的精确像素位置。
        offset = _scroll.offset + point.dy - prepend.globalY;
        _appendViewportOffset = offset;
      }
    }
    _page = _spreadStart(_pageFor(offset));
    if (!_paged) {
      _scroll.jumpTo(offset.clamp(0, _scroll.position.maxScrollExtent));
    }
    _ready = true;
    widget.snapshotController?._attach(this);
    _warmPipeline();
    _measuring = false;
    setState(() {});
    if (_restoreStatus == TextRangeStatus.resolved) {
      _reportPosition(preserveAnchor: !keepLeading && paragraphIndex != null);
    }
    _reportPagination();
  }

  int _pageFor(double offset) {
    var low = 0;
    var high = _breaks.length - 2;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (_breaks[middle] <= offset + 0.01) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  void _scrolled() {
    if (_paged || _measuring || !_ready) return;
    _appendViewportOffset = null;
    _page = _spreadStart(_pageFor(_scroll.offset));
    _reportPosition();
    _reportPagination();
  }

  void _reportPosition({bool preserveAnchor = false}) {
    final content = _content;
    if (content == null || (!_paged && !_scroll.hasClients)) return;
    final offset = _paged ? _breaks[_page] : _scroll.offset;
    int? paragraphIndex;
    int? characterOffset;
    for (var i = 0; i < _paragraphs.length; i++) {
      final paragraph = _paragraphs[i];
      final top = paragraph.localToGlobal(Offset.zero, ancestor: content).dy;
      if (top + paragraph.size.height <= offset) continue;
      final localY = math.max(0.0, offset - top);
      final nearest = paragraph.getPositionForOffset(Offset(0, localY + 0.1));
      final lineHeight = paragraph.getFullHeightForCaret(nearest);
      final character = paragraph
          .getPositionForOffset(Offset(0, localY + lineHeight / 2))
          .offset;
      final anchor = TextPosition(offset: character);
      final anchorY =
          top +
          paragraph.getOffsetForCaret(anchor, Rect.zero).dy +
          paragraph.getFullHeightForCaret(anchor) / 2;
      // 分页和滚动都可能停在上一段的尾部行距内，不能把已离屏的末行保存为锚点。
      if (anchorY < offset - 0.01) continue;
      paragraphIndex = i;
      characterOffset = character;
      break;
    }
    final index = widget.textIndex;
    final anchorParagraph = preserveAnchor
        ? _position.paragraphIndex
        : paragraphIndex;
    final anchorCharacter = preserveAnchor
        ? _position.characterOffset
        : characterOffset;
    TextRange? range;
    if (anchorParagraph != null &&
        anchorCharacter != null &&
        anchorParagraph < _textOffsets.length &&
        index != null) {
      final start = _textOffsets[anchorParagraph];
      if (start == null &&
          anchorParagraph < widget.leadingNonContentParagraphs) {
        range = index.range(index.start, index.start);
      } else if (start != null) {
        final offset =
            start +
            FlowTextIndex.normalizedOffset(
              _paragraphs[anchorParagraph].text.toPlainText(),
              anchorCharacter,
            );
        range = index.range(offset, offset);
      }
    }
    if (!preserveAnchor && _restoreStatus != TextRangeStatus.resolved) {
      setState(() => _restoreStatus = TextRangeStatus.resolved);
    }
    _position = TextOffsetLocator(
      textRange: preserveAnchor ? (_position.textRange ?? range) : range,
      chapterId: widget.position.chapterId,
      chapterIndex: widget.position.chapterIndex,
      offset: offset.round().clamp(0, 1 << 31),
      paragraphIndex: preserveAnchor
          ? _position.paragraphIndex
          : paragraphIndex,
      characterOffset: preserveAnchor
          ? _position.characterOffset
          : characterOffset,
    );
    _leadingScroll =
        !_paged &&
        anchorParagraph != null &&
        anchorParagraph < widget.leadingNonContentParagraphs;
    widget.onPositionChanged(_position);
  }

  void _warmPipeline() {
    if (!_paged || widget.previewOnly || _curlPipelineWarming) return;
    _curlPipelineWarming = true;
    final size = _pageSize, ratio = _textureRatio;
    final paper = widget.paperColor;
    // 在首次真实正文已绘制后预热同一材质和阴影，不等第一次触摸才创建 GPU 管线。
    // 借用的快照由本任务独占，页面卸载不影响释放；不改变滚动或阅读位置。
    ui.Image? image;
    unawaited(() async {
      try {
        image = _capturePage(_page);
        await warmCurlMesh(
          [image!, image!],
          size: size,
          pixelRatio: ratio,
          spread: false,
          opaquePages: true,
          paperColor: paper,
        );
      } catch (_) {
        // 预热失败不阻断正文；后续实际绘制和下一次阅读仍可重试。
        _curlPipelineWarming = false;
      } finally {
        image?.dispose();
      }
    }());
  }

  void _showPage(int page) {
    _appendViewportOffset = null;
    setState(() => _page = _spreadStart(page));
    if (_paged) {
      _reportPosition();
    } else {
      _scroll.jumpTo(_breaks[_page]);
    }
    _reportPagination();
  }

  // 直接截取内容层中的页区间，不滚动正文，也不生成整章的大纹理。
  ui.Image _capturePage(int page) {
    final content = _content as _RenderPageContentBoundary;
    final padding = widget.pagePadding;
    final ratio = _textureRatio;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);
    canvas.drawRect(
      Rect.fromLTWH(
        0,
        0,
        (_pageSize.width * ratio).ceil() / ratio,
        (_pageSize.height * ratio).ceil() / ratio,
      ),
      Paint()
        ..color = widget.paperColor
        ..isAntiAlias = false,
    );
    final images = <ui.Image>[];
    try {
      for (var column = 0; column < _pagesPerView; column++) {
        final index = page + column;
        if (index >= _breaks.length - 1) break;
        final height = math.min(_height, _breaks[index + 1] - _breaks[index]);
        final image = content.capture(
          Rect.fromLTWH(0, _breaks[index], content.size.width, height),
          pixelRatio: ratio,
        );
        images.add(image);
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromLTWH(
            (widget.rightToLeft ? _pagesPerView - column - 1 : column) *
                    _pageSize.width /
                    _pagesPerView +
                padding.left,
            padding.top,
            content.size.width,
            height,
          ),
          Paint(),
        );
      }
      final picture = recorder.endRecording();
      try {
        return picture.toImageSync(
          (_pageSize.width * ratio).ceil(),
          (_pageSize.height * ratio).ceil(),
        );
      } finally {
        picture.dispose();
      }
    } finally {
      for (final image in images) {
        image.dispose();
      }
    }
  }

  // 两张页面最多约 32 MiB RGBA；大桌面窗口也不按整章高度分配。
  double get _textureRatio => math.min(
    MediaQuery.devicePixelRatioOf(context),
    math.min(
      4096 / math.max(_pageSize.width, _pageSize.height),
      math.sqrt(4 * 1024 * 1024 / (_pageSize.width * _pageSize.height)),
    ),
  );

  Future<CurlTurnPages?> _prepareTurn(int direction) async {
    if (!_ready) return null;
    final page = _page + direction * _pagesPerView;
    final chapterTurn = page < 0 || page >= _breaks.length - 1;
    if (chapterTurn &&
        ((widget.prepareChapter == null && widget.captureChapterPage == null) ||
            (direction < 0 ? widget.onPreviousChapter : widget.onNextChapter) ==
                null)) {
      return null;
    }
    final revision = _revision;
    final sourcePage = _page;
    ui.Image? current, target;
    try {
      if (!chapterTurn) {
        current = _capturePage(_page);
        target = _capturePage(page);
      } else if (widget.captureChapterPage != null) {
        target = await widget.captureChapterPage!(direction);
        if (!mounted ||
            revision != _revision ||
            sourcePage != _page ||
            target == null) {
          return null;
        }
        current = _capturePage(_page);
      } else {
        final builder = await widget.prepareChapter!(direction);
        if (!mounted ||
            revision != _revision ||
            sourcePage != _page ||
            builder == null) {
          return null;
        }
        final ready = Completer<void>();
        setState(() {
          _preview = builder;
          _previewReady = ready;
        });
        await ready.future;
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || revision != _revision || sourcePage != _page) {
          return null;
        }
        current = _capturePage(_page);
        final boundary =
            _previewKey.currentContext!.findRenderObject()
                as RenderRepaintBoundary;
        target = boundary.toImageSync(pixelRatio: _textureRatio);
      }
      if (_doublePage) {
        final faces = <ui.Image>[];
        try {
          for (final image
              in direction > 0 ? [current, target] : [target, current]) {
            for (var half = 0; half < 2; half++) {
              faces.add(
                _captureFace(image, widget.rightToLeft ? 1 - half : half),
              );
            }
          }
          return CurlTurnPages.spread(faces);
        } catch (_) {
          for (final image in faces) {
            image.dispose();
          }
          rethrow;
        }
      }
      final result = CurlTurnPages(current: current, target: target);
      current = target = null;
      return result;
    } finally {
      current?.dispose();
      target?.dispose();
      if (mounted && revision == _revision && _preview != null) {
        setState(_clearPreview);
      }
    }
  }

  ui.Image _captureFace(ui.Image image, int half) {
    final width = image.width / 2;
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      Rect.fromLTWH(half * width, 0, width, image.height.toDouble()),
      Rect.fromLTWH(0, 0, width.ceilToDouble(), image.height.toDouble()),
      Paint(),
    );
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(width.ceil(), image.height);
    } finally {
      picture.dispose();
    }
  }

  bool _autoChapterRequested = false;
  ReaderScrollResult _autoScroll(double distance) {
    if (!mounted || !_ready || !_scroll.hasClients || _measuring) {
      return ReaderScrollResult.waiting;
    }
    if (_restoreStatus != TextRangeStatus.resolved) {
      return ReaderScrollResult.end;
    }
    final position = _scroll.position;
    if (position.extentAfter <= .5) {
      if (widget.onNextChapter == null) return ReaderScrollResult.end;
      if (!_autoChapterRequested) {
        _autoChapterRequested = true;
        widget.onNextChapter!();
      }
      return ReaderScrollResult.waiting;
    }
    _scroll.jumpTo(
      (_scroll.offset + distance).clamp(0, position.maxScrollExtent),
    );
    return ReaderScrollResult.moved;
  }

  void _turn(int delta) {
    if (!_ready) return;
    _selectionContext++;
    if (!_paged) {
      final current = _scroll.offset;
      final target = (current + delta * _height).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      if (target != current) {
        unawaited(
          _scroll.animateTo(
            target,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          ),
        );
      } else if (delta < 0) {
        widget.onPreviousChapter?.call();
      } else {
        widget.onNextChapter?.call();
      }
      return;
    }
    final next = _page + delta * _pagesPerView;
    _revision++;
    _clearPreview();
    if (next < 0) {
      widget.onPreviousChapter?.call();
    } else if (next >= _breaks.length - 1) {
      widget.onNextChapter?.call();
    } else {
      _showPage(next);
    }
  }

  bool _turnForSelection(int direction) {
    if (!_ready || widget.previewOnly) return false;
    if (!_paged) {
      if (!_scroll.hasClients) return false;
      final next = (_scroll.offset + direction * _height * .75).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      if ((next - _scroll.offset).abs() < .01) return false;
      _scroll.jumpTo(next);
      return true;
    }
    final next = _page + direction * _pagesPerView;
    // 只在当前正文带中翻页，不调用章／窗口边界导航。
    if (next < 0 || next >= _breaks.length - 1) return false;
    _revision++;
    _clearPreview();
    _showPage(next);
    return true;
  }

  Rect? _spreadPageBounds(bool second) {
    final key = second ? _rightSelectionViewportKey : _selectionViewportKey;
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final body = widget.pagePadding.deflateRect(
      box.localToGlobal(Offset.zero) & box.size,
    );
    final page = _page + (second ? 1 : 0);
    if (!_ready || page >= _breaks.length - 1) return null;
    // 短页下方仍有整页纸色，但文字已被 PageClipper 裁掉。
    // 手柄和选文命中只能使用实际绘制区，不能命中另一份离屏正文。
    return Rect.fromLTWH(
      body.left,
      body.top,
      body.width,
      math.min(body.height, _breaks[page + 1] - _breaks[page]),
    );
  }

  Rect? _selectionViewport() {
    final key = _doublePage ? _spreadViewportKey : _selectionViewportKey;
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Offset? _selectionPosition(int offset, bool start, {int? leadingParagraphs}) {
    final character = start ? offset : offset - 1;
    for (
      var i = leadingParagraphs ?? widget.leadingNonContentParagraphs;
      i < _paragraphs.length;
      i++
    ) {
      final from = _textOffsets[i];
      if (from == null) continue;
      final paragraph = _paragraphs[i];
      final text = paragraph.text.toPlainText();
      if (character < from ||
          character >= from + FlowTextIndex.normalize(text).length) {
        continue;
      }
      final raw = FlowTextIndex.paragraphOffset(text, character - from);
      final cluster = CharacterRange.at(text, raw, raw + 1);
      final boxes = paragraph
          .getBoxesForSelection(
            TextSelection(
              baseOffset: cluster.stringBeforeLength,
              extentOffset: cluster.stringBeforeLength + cluster.current.length,
            ),
          )
          .where((box) => !box.toRect().isEmpty)
          .toList();
      if (boxes.isEmpty) return null;
      final box = start ? boxes.first : boxes.last;
      final rect = box.toRect();
      final right = start != (box.direction == TextDirection.ltr);
      // 双向段落中数字串与相邻文字可共享边界光标；进入字形内部的
      // 对应半幅，避免极近边界的点被反解到整串数字之前。
      final inset = rect.width / 4;
      return paragraph.localToGlobal(
        Offset(right ? rect.right - inset : rect.left + inset, rect.center.dy),
      );
    }
    return null;
  }

  List<Rect> _selectionRects(TextRange range) {
    if (_measuring || _paragraphs.length != _textOffsets.length) {
      return const [];
    }
    final result = <Rect>[];
    for (
      var i = widget.leadingNonContentParagraphs;
      i < _paragraphs.length;
      i++
    ) {
      final from = _textOffsets[i];
      if (from == null) continue;
      final paragraph = _paragraphs[i];
      if (!paragraph.attached || !paragraph.hasSize) continue;
      final text = paragraph.text.toPlainText();
      final length = FlowTextIndex.normalize(text).length;
      final start = (range.start - from).clamp(0, length);
      final end = (range.end - from).clamp(0, length);
      if (start >= end) continue;
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(
          baseOffset: FlowTextIndex.paragraphOffset(text, start),
          extentOffset: FlowTextIndex.paragraphOffset(text, end - 1) + 1,
        ),
      )) {
        // 缓存当前正文带中的完整选中字形，由祖先负责视口裁剪；否则松手后
        // 普通滚轮移动会把旧视口矩形滚走，新的可见选文无法继续右键命中。
        final rect = MatrixUtils.transformRect(
          paragraph.getTransformTo(null),
          box.toRect(),
        );
        if (rect.isFinite && !rect.isEmpty) {
          result.addAll(
            _doublePage ? _spreadSelection.visibleRects(rect) : [rect],
          );
        }
      }
    }
    return result;
  }

  Offset _selectionEdgePosition(Offset position) {
    final page = _selectionViewport();
    if (page == null) return position;
    var body = widget.pagePadding.deflateRect(page);
    if (body.width <= .02 || body.height <= .02) return position;
    final content = _content;
    if (_doublePage && _ready) {
      final second = _spreadSelection.isSecondPage(position);
      body = _spreadPageBounds(second) ?? body;
      final origin = MatrixUtils.transformPoint(
        _spreadSelection.pageDelegate(second).getTransformTo(null),
        Offset.zero,
      );
      final correction =
          origin.dy - (body.top - _breaks[_page + (second ? 1 : 0)]);
      final shift = Offset(0, correction);
      position = _spreadSelection.canonicalPosition(position + shift);
      body = Rect.fromPoints(
        _spreadSelection.canonicalPosition(body.topLeft + shift),
        _spreadSelection.canonicalPosition(body.bottomRight + shift),
      );
    } else if (_paged && _ready && content != null && content.attached) {
      // 逻辑页已提交而 Transform 尚未绘制时，把当前指针投到新页在旧
      // 渲染坐标中的位置；端点即可与切页同步更新，无需等下一帧。
      final correction =
          content.localToGlobal(Offset.zero).dy - (body.top - _breaks[_page]);
      if (correction.abs() > .01) {
        final shift = Offset(0, correction);
        body = body.shift(shift);
        position += shift;
      }
    }
    var distance = double.infinity;
    Offset? target;
    // 留白中的裸坐标会被 Flutter 当作整个 Selectable 的首尾；按可见字形夹取，
    // 既支持页边停留，也不把段落边距误当作整章边界。
    for (
      var i = widget.leadingNonContentParagraphs;
      i < _paragraphs.length;
      i++
    ) {
      final paragraph = _paragraphs[i];
      if (paragraph.registrar == null ||
          (widget.textIndex != null && _textOffsets[i] == null)) {
        continue;
      }
      final transform = paragraph.getTransformTo(null);
      final bounds = MatrixUtils.transformRect(
        transform,
        Offset.zero & paragraph.size,
      );
      if (!bounds.overlaps(body)) continue;
      final text = paragraph.text.toPlainText();
      final nearest = paragraph
          .getPositionForOffset(paragraph.globalToLocal(position))
          .offset;
      for (final character in [nearest, nearest - 1]) {
        if (character < 0 || character >= text.length) continue;
        for (final box in paragraph.getBoxesForSelection(
          TextSelection(baseOffset: character, extentOffset: character + 1),
        )) {
          final glyph = MatrixUtils.transformRect(
            transform,
            box.toRect(),
          ).intersect(body);
          if (glyph.width <= .02 || glyph.height <= .02) continue;
          final candidate = Offset(
            position.dx.clamp(glyph.left + .01, glyph.right - .01),
            position.dy.clamp(glyph.top + .01, glyph.bottom - .01),
          );
          final delta = (candidate - position).distanceSquared;
          if (delta < distance) {
            distance = delta;
            target = candidate;
          }
        }
      }
    }
    return target ??
        Offset(
          position.dx.clamp(body.left + .01, body.right - .01),
          position.dy.clamp(body.top + .01, body.bottom - .01),
        );
  }

  FlowPagination get _pagination => FlowPagination(
    pageIndex: _page,
    pageCount: _breaks.length - 1,
    progression: _ready && (_paged || _scroll.hasClients)
        ? ((_paged
                      ? _breaks[math.min(
                          _page + _pagesPerView,
                          _breaks.length - 1,
                        )]
                      : _scroll.offset + _height) /
                  math.max(1.0, _content!.size.height))
              .clamp(0.0, 1.0)
        : null,
    canGoBack:
        (_paged ? _page > 0 : _scroll.hasClients && _scroll.offset > 1) ||
        widget.onPreviousChapter != null,
    canGoForward:
        (_paged
            ? _page + _pagesPerView < _breaks.length - 1
            : _scroll.hasClients && _scroll.position.extentAfter > 1) ||
        widget.onNextChapter != null,
    scrollBy: _paged ? null : _autoScroll,
    onPreviousPage: () => _turn(-1),
    onNextPage: () => _turn(1),
    onPageSelected: (index) {
      if (!_ready) return;
      _selectionContext++;
      _revision++;
      _clearPreview();
      _showPage(index.clamp(0, _breaks.length - 2));
    },
  );

  void _reportPagination() {
    final onChanged = widget.onPaginationChanged;
    if (onChanged == null) return;
    final pagination = _pagination;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) onChanged(pagination);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_restoreStatus != TextRangeStatus.resolved && !widget.previewOnly)
          SizedBox(
            width: double.infinity,
            child: Material(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  AppLocalizations.of(context).readingPositionUnavailable,
                  key: const Key('flow-position-unavailable'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final padding = widget.pagePadding;
              final size = constraints.biggest;
              final height = math.max(1.0, size.height - padding.vertical);
              if (_pageSize != size) {
                _leadingScroll = false;
                _appendViewportOffset = null;
                _revision++;
                _clearPreview();
                _pageSize = size;
                _scheduleMeasure();
              }
              if (_height != height) {
                _height = height;
                _scheduleMeasure();
              }
              _spreadSelection.enabled = _doublePage && !widget.previewOnly;
              if (_spreadSelection.enabled) _spreadSelection.layoutDidChange();
              Widget selectContent(Widget content) => FlowTextSelection(
                resolveRange: (start, end, selectedText) => widget.textIndex
                    ?.selectionRange(_selectionTexts, start, end, selectedText),
                selectionText: widget.textIndex?.textFor,
                onAnnotate: widget.onAnnotate,
                onSelectionChanged: widget.onSelectionChanged,
                onSelectAll: widget.onSelectAll,
                onSelectionBoundary: widget.onSelectionBoundary,
                selectionPosition: _selectionPosition,
                selectionRegistrationRevision: _doublePage
                    ? () => _spreadSelection.registrationRevision
                    : null,
                selectionRects: _selectionRects,
                selectionContentRange: widget.textIndex?.range(
                  widget.textIndex!.start,
                  widget.textIndex!.end,
                ),
                selectionNavigationContext: (
                  _selectionContext,
                  _pageSize,
                  widget.mode,
                  widget.selectionLayoutContext,
                ),
                onSelectionPageTurn:
                    _paged || widget.onSelectionBoundary != null
                    ? _turnForSelection
                    : null,
                selectionScroll: !_paged,
                selectionBodyPaging: _doublePage,
                selectionViewport: _selectionViewport,
                selectionEdgePosition: _selectionEdgePosition,
                selectionRightToLeft: widget.rightToLeft,
                pageTurnContext: (
                  widget.contentRevision,
                  _selectionContext,
                  _pageSize,
                  widget.mode,
                ),
                child: content,
              );

              Widget pageViewport({required bool right}) {
                final page = _page + (right ? 1 : 0);
                if (right && (!_ready || page >= _breaks.length - 1)) {
                  return ColoredBox(color: widget.paperColor);
                }
                final visibleHeight = _paged && _ready
                    ? math.min(_height, _breaks[page + 1] - _breaks[page])
                    : _height;
                Widget content = SizedBox(
                  width: math.max(
                    1,
                    size.width / _pagesPerView - padding.horizontal,
                  ),
                  child: right
                      ? (widget.rightPageChild ?? widget.child)
                      : widget.child,
                );
                if (!widget.previewOnly) {
                  content = _doublePage
                      ? SelectionContainer(
                          delegate: _spreadSelection.pageDelegate(right),
                          child: content,
                        )
                      : selectContent(content);
                }

                if (widget.annotations.isNotEmpty && widget.textIndex != null) {
                  content = CustomPaint(
                    painter: _AnnotationPainter(
                      annotations: widget.annotations,
                      index: widget.textIndex!,
                      paragraphs: _paragraphs,
                      offsets: _textOffsets,
                      content: _content,
                    ),
                    child: content,
                  );
                }
                if (!right) {
                  content = NotificationListener<SizeChangedLayoutNotification>(
                    onNotification: (_) {
                      _scheduleMeasure();
                      return true;
                    },
                    child: SizeChangedLayoutNotifier(
                      child: _PageContentBoundary(
                        key: _contentKey,
                        child: content,
                      ),
                    ),
                  );
                }
                content = FlowMediaViewport(
                  pageHeight: height,
                  scroll: _paged ? null : _scroll,
                  bounds: () {
                    if (!_ready || widget.previewOnly) return null;
                    if (_paged) return _spreadPageBounds(right);
                    final rect = _selectionViewport();
                    return rect == null ? null : widget.pagePadding.deflateRect(rect);
                  },
                  child: content,
                );
                return ColoredBox(
                  key: right
                      ? _rightSelectionViewportKey
                      : _selectionViewportKey,
                  color: widget.paperColor,
                  child: Padding(
                    padding: padding,
                    child: ClipRect(
                      clipper: _PageClipper(visibleHeight),
                      // 分页正文按页边界直接绘制，左右页在同一帧更新。
                      child: _paged
                          ? OverflowBox(
                              key: Key(
                                right
                                    ? 'flow-content-right-page'
                                    : 'flow-content-page',
                              ),
                              alignment: Alignment.topLeft,
                              minHeight: 0,
                              maxHeight: double.infinity,
                              child: Transform.translate(
                                offset: Offset(0, _ready ? -_breaks[page] : 0),
                                child: content,
                              ),
                            )
                          : SingleChildScrollView(
                              key: const Key('flow-content-scroll'),
                              controller: _scroll,
                              child: content,
                            ),
                    ),
                  ),
                );
              }

              Widget viewport = pageViewport(right: false);
              if (_doublePage) {
                viewport = Row(
                  key: _spreadViewportKey,
                  textDirection: widget.rightToLeft
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  children: [
                    Expanded(child: viewport),
                    Expanded(child: pageViewport(right: true)),
                  ],
                );
                if (!widget.previewOnly) {
                  viewport = selectContent(
                    SelectionContainer(
                      delegate: _spreadSelection,
                      child: viewport,
                    ),
                  );
                }
              }
              if (_paged) {
                {
                  viewport = PageCurlViewport(
                    renderer: widget.renderer,
                    rtl: widget.rightToLeft,
                    slide: widget.mode == TextReadingMode.horizontal,
                    enabled: !widget.previewOnly,
                    reserveSelectionModifier: true,
                    revision: (_revision, _page, widget.paperColor),
                    paperColor: widget.paperColor,
                    prepareTurn: _prepareTurn,
                    onTurn: _turn,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_preview case final builder?)
                          IgnorePointer(
                            child: ExcludeSemantics(
                              child: RepaintBoundary(
                                key: _previewKey,
                                child: ExcludeFocus(
                                  child: builder(() {
                                    final ready = _previewReady;
                                    if (ready != null && !ready.isCompleted) {
                                      ready.complete();
                                    }
                                  }),
                                ),
                              ),
                            ),
                          ),
                        viewport,
                      ],
                    ),
                  );
                }
                if (ReaderAssistance.of(context) == null) {
                  viewport = CallbackShortcuts(
                    bindings: {
                      const SingleActivator(
                        LogicalKeyboardKey.arrowRight,
                      ): () =>
                          _turn(widget.rightToLeft ? -1 : 1),
                      const SingleActivator(LogicalKeyboardKey.pageDown): () =>
                          _turn(1),
                      const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                          _turn(widget.rightToLeft ? 1 : -1),
                      const SingleActivator(LogicalKeyboardKey.pageUp): () =>
                          _turn(-1),
                    },
                    child: Focus(
                      autofocus: !widget.previewOnly,
                      canRequestFocus: !widget.previewOnly,
                      child: viewport,
                    ),
                  );
                }
              }
              return viewport;
            },
          ),
        ),
        if (_paged)
          if (widget.controlsBuilder != null)
            widget.controlsBuilder!(context, _pagination)
          else
            Row(
              textDirection: widget.rightToLeft
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: AppLocalizations.of(context).previousPage,
                  onPressed: _page > 0 || widget.onPreviousChapter != null
                      ? () => _turn(-1)
                      : null,
                  icon: Icon(
                    widget.rightToLeft
                        ? Icons.chevron_right
                        : Icons.chevron_left,
                  ),
                ),
                Flexible(
                  child: Text(
                    AppLocalizations.of(context)
                        .pageProgress(_page + 1, _breaks.length - 1),
                    key: const Key('flow-page-progress'),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  tooltip: AppLocalizations.of(context).nextPage,
                  onPressed:
                      _page < _breaks.length - 2 || widget.onNextChapter != null
                      ? () => _turn(1)
                      : null,
                  icon: Icon(
                    widget.rightToLeft
                        ? Icons.chevron_left
                        : Icons.chevron_right,
                  ),
                ),
              ],
            ),
      ],
    );
  }
}

bool _samePosition(TextOffsetLocator a, TextOffsetLocator b) =>
    a.chapterIndex == b.chapterIndex &&
    a.offset == b.offset &&
    a.chapterId == b.chapterId &&
    a.paragraphIndex == b.paragraphIndex &&
    a.characterOffset == b.characterOffset &&
    a.textRange?.chapterKey == b.textRange?.chapterKey &&
    a.textRange?.revision == b.textRange?.revision &&
    a.textRange?.version == b.textRange?.version &&
    a.textRange?.start == b.textRange?.start &&
    a.textRange?.end == b.textRange?.end;

class _AnnotationPainter extends CustomPainter {
  _AnnotationPainter({
    required this.annotations,
    required this.index,
    required this.paragraphs,
    required this.offsets,
    required this.content,
  });
  final List<ReadingHighlight> annotations;
  final FlowTextIndex index;
  final List<RenderParagraph> paragraphs;
  final List<int?> offsets;
  final RenderBox? content;

  @override
  void paint(Canvas canvas, Size size) {
    final root = content;
    if (root == null || !root.attached || paragraphs.length != offsets.length) {
      return;
    }
    final ranges = [
      for (final annotation in annotations.reversed)
        for (final locator in annotation.locator.textSegments)
          if (locator.textRange != null &&
              index.validate(locator.textRange!) == TextRangeStatus.resolved)
            (annotation: annotation, range: locator.textRange!),
    ];
    final clip = canvas.getLocalClipBounds();
    for (var i = 0; i < paragraphs.length; i++) {
      final start = offsets[i];
      if (start == null) continue;
      final paragraph = paragraphs[i];
      if (!paragraph.attached) continue;
      final origin = paragraph.localToGlobal(Offset.zero, ancestor: root);
      if (!(origin & paragraph.size).overlaps(clip)) continue;
      final text = paragraph.text.toPlainText();
      final end = start + FlowTextIndex.normalize(text).length;
      for (final part in ranges) {
        final annotation = part.annotation;
        final range = part.range;
        final from = math.max(start, range.start);
        final to = math.min(end, range.end);
        if (from >= to) continue;
        final selection = TextSelection(
          baseOffset: FlowTextIndex.paragraphOffset(text, from - start),
          extentOffset: FlowTextIndex.paragraphOffset(text, to - start - 1) + 1,
        );
        final paint = Paint()
          ..color = annotationColor(annotation.color).withValues(alpha: .35);
        for (final box in paragraph.getBoxesForSelection(selection)) {
          canvas.drawRect(box.toRect().shift(origin), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnnotationPainter oldDelegate) => true;
}

class _PageClipper extends CustomClipper<Rect> {
  const _PageClipper(this.height);
  final double height;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width, height);

  @override
  bool shouldReclip(_PageClipper oldClipper) => oldClipper.height != height;
}

// 在 RenderObject 内访问合成层，只允许按当前页区域截图。
class _PageContentBoundary extends SingleChildRenderObjectWidget {
  const _PageContentBoundary({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPageContentBoundary();
}

class _RenderPageContentBoundary extends RenderRepaintBoundary {
  ui.Image capture(Rect bounds, {required double pixelRatio}) {
    assert(!debugNeedsPaint);
    return (layer! as OffsetLayer).toImageSync(bounds, pixelRatio: pixelRatio);
  }
}
