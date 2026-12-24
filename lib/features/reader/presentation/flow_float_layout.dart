part of 'flow_reader_page.dart';

/// 表格、列表、音视频和有装饰的块保留各自的布局与选择边界。
FlowBlock? _wrapParagraph(FlowBlock block) {
  if (block.kind == FlowBlockKind.group &&
      block.children.length == 1 &&
      block.margin != null &&
      block.padding == null &&
      block.background == null &&
      block.decoration == null &&
      block.boxKind == FlowBlockKind.paragraph) {
    block = block.children.single;
  }
  if (block.kind != FlowBlockKind.paragraph ||
      block.marker != null ||
      block.inlines.any(
        (run) =>
            run.media != null ||
            run.formula != null ||
            run.isTable ||
            run.isImage && run.floating == null,
      )) {
    return null;
  }
  return block;
}

bool _startsFloat(FlowBlock block) =>
    _wrapParagraph(block)?.inlines.any((r) => r.floating != null) == true;

List<Widget> _wrapFlowBlocks(
  List<FlowBlock> blocks,
  TextReadingPreferences preferences,
  _FlowLinkRecognizer links,
  List<Widget> Function(List<FlowBlock>) normal,
  double maxHeight,
) {
  final result = <Widget>[];
  int start = 0;
  while (start < blocks.length) {
    final first = blocks.indexWhere(_startsFloat, start);
    if (first < 0) {
      result.addAll(normal(blocks.sublist(start)));
      break;
    }
    if (first > start) result.addAll(normal(blocks.sublist(start, first)));
    start = first + 1;
    while (start < blocks.length && _wrapParagraph(blocks[start]) != null) {
      start++;
    }
    final group = blocks.sublist(first, start);
    final images = <Uint8List>{
      for (final block in group)
        for (final run in _wrapParagraph(block)!.inlines)
          if (run.floating != null &&
              run.imageBytes != null &&
              run.imageMimeType != 'image/svg+xml' &&
              (run.imageLayout!.width == null ||
                  run.imageLayout!.height == null))
            run.imageBytes!,
    };
    Widget layout(Map<Uint8List, Size> sizes) => LayoutBuilder(
      builder: (context, constraints) {
        final viewport = context
            .dependOnInheritedWidgetOfExactType<FlowMediaViewport>();
        return _FloatLayout(
          context,
          preferences,
          links,
          constraints.maxWidth,
          viewport?.pageHeight ?? maxHeight,
          sizes,
        ).build(group, normal);
      },
    );
    result.add(
      images.isEmpty
          ? layout(const {})
          : FutureBuilder(
              future: _floatSizes(images),
              builder: (_, snapshot) => layout(snapshot.data ?? const {}),
            ),
    );
  }
  return result;
}

Future<Map<Uint8List, Size>> _floatSizes(Set<Uint8List> images) async {
  final sizes = <Uint8List, Size>{};
  for (final bytes in images) {
    try {
      sizes[bytes] = await ReaderImage.rasterSize(bytes);
    } catch (_) {
      // ReaderImage 负责显示损坏图片，排版保留占位。
    }
  }
  return sizes;
}

typedef _FloatBox = ({Rect rect, FlowFloatSide side});

/// 仅在图片占据行宽期间切分段落。每片仍使用原生 Text.rich，按源顺序
/// 加入渲染树，供选文、批注、朗读和页首定位共用同一套字符投影。
class _FloatLayout {
  _FloatLayout(
    this.context,
    this.preferences,
    this.links,
    this.width,
    this.pageHeight,
    this.sizes,
  );

  final BuildContext context;
  final TextReadingPreferences preferences;
  final _FlowLinkRecognizer links;
  final double width;
  final double pageHeight;
  final Map<Uint8List, Size> sizes;
  late final scaler = MediaQuery.textScalerOf(context);
  late final em = scaler.scale(preferences.fontSize);
  final active = <_FloatBox>[];
  final children = <Widget>[];
  double y = 0;
  double floatStart = 0;
  double marginLeft = 0, marginRight = 0;
  double get left => active
      .where((b) => b.side == FlowFloatSide.left)
      .fold(marginLeft, (x, b) => math.max(x, b.rect.right));
  double get right => active
      .where((b) => b.side == FlowFloatSide.right)
      .fold(width - marginRight, (x, b) => math.min(x, b.rect.left));
  double get nextBottom => active.map((b) => b.rect.bottom).reduce(math.min);

  void advance(double bottom) {
    y = math.max(y, bottom);
    active.removeWhere((b) => b.rect.bottom <= y);
  }

  void clear(FlowClear side) {
    var bottom = y;
    for (final box in active) {
      if (side == FlowClear.both ||
          (side == FlowClear.left) == (box.side == FlowFloatSide.left)) {
        bottom = math.max(bottom, box.rect.bottom);
      }
    }
    advance(bottom);
  }

  double dimension(FlowLength? value) {
    final resolved =
        value?.resolve(
          fontSize: em,
          rootFontSize: em,
          containingWidth: width,
        ) ??
        0;
    return resolved.isFinite && resolved > 0 ? resolved : 0;
  }

  // 窄窗口下限制左右边距，给图片和文字保留空间。
  double horizontal(FlowLength? value) => math.min(width / 5, dimension(value));
  double vertical(FlowLength? value) =>
      math.min(pageHeight / 4, dimension(value));

  Widget build(
    List<FlowBlock> blocks,
    List<Widget> Function(List<FlowBlock>) normal,
  ) {
    final widgets = <Widget>[];
    var i = 0;
    while (i < blocks.length) {
      if (active.isEmpty && !_startsFloat(blocks[i])) {
        final start = i;
        while (i < blocks.length && !_startsFloat(blocks[i])) {
          i++;
        }
        widgets.addAll(normal(blocks.sublist(start, i)));
        continue;
      }
      final item = blocks[i++];
      final block = _wrapParagraph(item)!;
      final margin = item.margin?.resolve(preferences.rightToLeft);
      marginLeft = horizontal(margin?.left);
      marginRight = horizontal(margin?.right);
      advance(y + vertical(margin?.top));
      final text = <FlowInline>[];
      var first = true;
      void flush() {
        if (text.isEmpty) return;
        // 相邻浮动图之间的 HTML 源码缩进不产生正文行。
        if (text.every((run) => run.text == ' ')) {
          text.clear();
          return;
        }
        paragraph(block, text, first);
        first = false;
        text.clear();
      }

      final runs = block.inlines;
      for (var j = 0; j < runs.length; j++) {
        final run = runs[j];
        if (run.clear case final side?) {
          flush();
          clear(side);
        } else if (run.floating case final floating?) {
          flush();
          picture(run, floating.figure ? runs.sublist(j + 1) : const []);
          if (floating.figure) break;
        } else {
          text.add(run);
        }
      }
      flush();
      if (margin != null || !first) {
        advance(
          y +
              (margin == null
                  ? preferences.paragraphSpacing
                  : vertical(margin.bottom)),
        );
      }
      if (i == blocks.length) clear(FlowClear.both);
      if (active.isEmpty) {
        widgets.add(
          SizedBox(
            height: y,
            width: width,
            child: Stack(clipBehavior: Clip.none, children: List.of(children)),
          ),
        );
        children.clear();
        y = 0;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets,
    );
  }

  void picture(FlowInline run, List<FlowInline> caption) {
    final floating = run.floating!;
    final layout = run.imageLayout!;
    final margin = floating.margin?.resolve(preferences.rightToLeft);
    final inset = EdgeInsets.fromLTRB(
      horizontal(margin?.left),
      vertical(margin?.top),
      horizontal(margin?.right),
      vertical(margin?.bottom),
    );
    final natural =
        sizes[run.imageBytes] ??
        Size(layout.intrinsicWidth ?? em * 6, layout.intrinsicHeight ?? em * 5);
    final ratio = natural.width / math.max(1, natural.height);
    final w = layout.width == null
        ? (layout.height == null
              ? natural.width
              : dimension(layout.height) * ratio)
        : dimension(layout.width);
    final h = layout.height == null
        ? w / math.max(.001, ratio)
        : dimension(layout.height);
    if (!w.isFinite || !h.isFinite || w <= 0 || h <= 0) return;
    final limit = math.max(
      1.0,
      width - marginLeft - marginRight - inset.horizontal,
    );
    var scale = math.min(1.0, limit / w);
    final side = floating.side;
    final style = Theme.of(context).textTheme.bodyLarge!.copyWith(
      fontSize: preferences.fontSize,
      height: preferences.lineHeight,
      color: _foregroundColor(preferences.appearance),
    );
    final label = TextSpan(
      style: style,
      children: _flowInlineSpans(
        context,
        caption,
        preferences,
        links,
        style: style,
      ),
    );
    final direction = preferences.rightToLeft
        ? TextDirection.rtl
        : TextDirection.ltr;
    final painter = TextPainter(
      text: label,
      textScaler: scaler,
      textDirection: direction,
      textAlign: TextAlign.center,
    );
    // 先为图注留高，缩图时维持图注宽度，避免反复换行。
    final boxWidth = w * scale;
    if (caption.isNotEmpty) painter.layout(maxWidth: boxWidth);
    final captionHeight = caption.isEmpty ? 0.0 : painter.height;
    painter.dispose();
    final budget = math.max(
      1.0,
      pageHeight -
          inset.vertical -
          captionHeight -
          (side == FlowFloatSide.center ? 0 : em * preferences.lineHeight),
    );
    scale = math.min(scale, budget / h);
    final imageHeight = h * scale;
    final imageWidth = w * scale;
    final contentWidth = caption.isEmpty ? imageWidth : boxWidth;
    final outerWidth = contentWidth + inset.horizontal;
    final outerHeight = imageHeight + captionHeight + inset.vertical;
    if (side == FlowFloatSide.center) clear(FlowClear.both);
    // 避免连续交错的浮动图把多页内容合并成一个不可断开的分页区间。
    while (active.isNotEmpty &&
        (right - left < outerWidth ||
            y + outerHeight - floatStart >
                pageHeight - em * preferences.lineHeight)) {
      advance(nextBottom);
    }
    final x = switch (side) {
      FlowFloatSide.left => left,
      FlowFloatSide.right => right - outerWidth,
      FlowFloatSide.center => left + (right - left - outerWidth) / 2,
    };
    children.add(
      Positioned(
        top: y + inset.top,
        left: x + inset.left,
        width: contentWidth,
        // 解码后即使整章高度未变，也要重建分页和选文坐标。
        child: SizeChangedLayoutNotifier(
          child: FlowFigureBoundary(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: imageWidth,
                  height: imageHeight,
                  child: _paragraphImage(
                    run,
                    layout,
                    preferences.fontSize,
                    preferences.fontSize,
                    links,
                    resolvedSize: Size(imageWidth, imageHeight),
                  ),
                ),
                if (caption.isNotEmpty)
                  Text.rich(
                    label,
                    textDirection: direction,
                    textAlign: TextAlign.center,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (side == FlowFloatSide.center) {
      advance(y + outerHeight);
    } else {
      if (active.isEmpty) floatStart = y;
      active.add((
        rect: Rect.fromLTWH(x, y, outerWidth, outerHeight),
        side: side,
      ));
    }
  }

  void paragraph(FlowBlock block, List<FlowInline> runs, bool first) {
    final style = _blockTextStyle(context, block, preferences, 1);
    final direction = (block.rightToLeft ?? preferences.rightToLeft)
        ? TextDirection.rtl
        : TextDirection.ltr;
    final align =
        _textAlignment(preferences.alignment) ??
        _blockTextAlignment(block.alignment);
    final spans = _flowInlineSpans(
      context,
      runs,
      preferences,
      links,
      style: style,
    ).cast<TextSpan>().toList();
    var indent = first ? em * preferences.firstLineIndent : 0.0;
    var offset = 0;
    while (offset < spans.length) {
      while (active.isNotEmpty && right - left < em * 2 + indent) {
        advance(nextBottom);
      }
      final available = math.max(1.0, right - left);
      final painter = TextPainter(
        text: TextSpan(style: style, children: spans.sublist(offset)),
        textScaler: scaler,
        textDirection: direction,
        textAlign: align,
      );
      final lineWidth = math.max(1.0, available - indent);
      painter.layout(minWidth: lineWidth, maxWidth: lineWidth);
      final limit = indent > 0
          ? 0.0
          : active.isEmpty
          ? double.infinity
          : nextBottom - y;
      var height = painter.height;
      var count = painter.plainText.length;
      if (height > limit) {
        var end = 0;
        var bottom = 0.0;
        for (final line in painter.computeLineMetrics()) {
          final range = painter.getLineBoundary(TextPosition(offset: end));
          end = range.end;
          if (end < count && painter.plainText.codeUnitAt(end) == 10) end++;
          bottom += line.height;
          if (bottom >= limit && end > 0) break;
        }
        if (end > 0 && end < count) {
          count = end;
          height = bottom;
        }
      }
      painter.dispose();
      final pieces = <TextSpan>[];
      while (offset < spans.length) {
        final span = spans[offset];
        final text = span.text!;
        if (text.length <= count) {
          pieces.add(spans[offset++]);
          count -= text.length;
        } else {
          TextSpan piece(String s) =>
              TextSpan(text: s, style: span.style, recognizer: span.recognizer);
          if (count > 0) {
            pieces.add(piece(text.substring(0, count)));
            spans[offset] = piece(text.substring(count));
          }
          break;
        }
      }
      final child = Text.rich(
        TextSpan(style: style, children: pieces),
        textDirection: direction,
        textAlign: align,
      );
      children.add(
        Positioned(
          top: y,
          left: left + (direction == TextDirection.ltr ? indent : 0),
          width: lineWidth,
          child: direction == TextDirection.rtl
              ? FlowParagraphSelection(child: child)
              : child,
        ),
      );
      advance(y + height);
      indent = 0;
    }
  }
}
