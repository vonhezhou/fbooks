import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_font_family_value.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/reading_locator.dart' as reading;
import 'package:fbooks/features/reader/presentation/epub_fixed_image_style.dart';
import 'package:fbooks/features/reader/presentation/reader_image.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:image/image.dart' as image;

part 'epub_fixed_columns.dart';
part 'epub_fixed_visibility.dart';
part 'epub_fixed_layers.dart';
part 'epub_vertical_preview.dart';

/// 预览期间只变换画布。关闭或不支持时返回空值，原阅读会话不发起跳转。
Future<reading.TextOffsetLocator?> showFixedPagePreview(
  BuildContext context,
  FixedPageLayout layout, {
  FlowReadingSession? session,
}) async {
  final chapter = layout.chapter;
  final navigator = Navigator.of(context);
  late final MaterialPageRoute<reading.TextOffsetLocator> route;
  final page = layout.buildPage(
    (range) {
      if (!route.isCurrent) return;
      navigator.pop(
        reading.TextOffsetLocator(
          chapterIndex: chapter.index,
          offset: 0,
          chapterId: range.chapterKey,
          textRange: range,
        ),
      );
    },
    onAmbiguous: () {
      if (!route.isCurrent) return;
      final ctx = route.subtreeContext;
      if (ctx == null) return;
      ScaffoldMessenger.of(ctx)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(ctx).epubZoomToSelect)),
        );
    },
  );

  Future<Widget?> loadSpread(FlowFixedSpreadSource reader) async {
    final partner = await reader.fixedSpreadPartner(chapter.index);
    if (!route.isCurrent ||
        partner == null ||
        (partner.index - chapter.index).abs() != 1) {
      return null;
    }
    final other = await reader.loadChapter(partner.index);
    if (!route.isCurrent || other.index != partner.index) return null;
    final adjacent = FixedPageLayout.parse(other);
    if (adjacent == null || !adjacent.canPair) return null;
    // 两页共用一个缩放比例，左右位置不随界面语言翻转。
    final neighbor = adjacent.buildPage((_) {});
    return FittedBox(
      fit: BoxFit.contain,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.ltr,
        children: partner.onLeft ? [neighbor, page] : [page, neighbor],
      ),
    );
  }

  var reset = 0;
  var paired = false;
  Future<Widget?>? spread;
  route = MaterialPageRoute(
    fullscreenDialog: true,
    builder: (context) => OrientationBuilder(
      builder: (context, orientation) {
        final landscape = orientation == Orientation.landscape;
        if (!landscape) paired = false;
        if (landscape && layout.canPair && session is FlowFixedSpreadSource) {
          spread ??= loadSpread(session);
        }
        return FutureBuilder<Widget?>(
          future: spread,
          builder: (context, snapshot) => StatefulBuilder(
            builder: (context, update) {
              final pair = landscape ? snapshot.data : null;
              final strings = AppLocalizations.of(context);
              return Scaffold(
                appBar: AppBar(
                  leading: const CloseButton(),
                  title: Text(
                    chapter.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: [
                    if (pair != null)
                      IconButton(
                        tooltip: paired
                            ? strings.singlePage
                            : strings.doublePage,
                        onPressed: () => update(() => paired = !paired),
                        icon: Icon(
                          paired ? Icons.crop_portrait : Icons.menu_book,
                        ),
                      ),
                    IconButton(
                      tooltip: strings.resetZoom,
                      onPressed: () => update(() => reset++),
                      icon: const Icon(Icons.center_focus_strong),
                    ),
                  ],
                ),
                body: SafeArea(
                  child: SizedBox.expand(
                    child: LayoutBuilder(
                      builder: (context, constraints) => InteractiveViewer(
                        // 切换页数、旋转或调整窗口时重置缩放和平移。
                        key: ValueKey((constraints.biggest, reset, paired)),
                        minScale: 1,
                        maxScale: 4,
                        child: paired && pair != null ? pair : page,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    ),
  );
  return navigator.push(route);
}

typedef _Paragraph = ({
  Offset origin,
  TextSpan span,
  reading.TextRange? range,
  double? width,
  TextAlign align,
  List<Rect> hits,
});

sealed class EpubLayoutPreview {
  FlowChapter get chapter;
  bool get canSelect;
  Future<reading.TextOffsetLocator?> show(
    BuildContext context,
    FlowReadingSession session,
  );

  static FutureOr<EpubLayoutPreview?> prepare(FlowChapter chapter) {
    if (chapter.layoutFeatures.contains(FlowLayoutFeature.verticalWriting)) {
      return VerticalTextPreview.parse(chapter);
    }
    return FixedPageLayout.prepare(chapter);
  }

  bool canNavigate(FlowChapter? current, reading.TextOffsetLocator target) {
    final range = target.textRange;
    return canSelect &&
        current != null &&
        current.index == chapter.index &&
        target.chapterIndex == current.index &&
        current.layoutFeatures.length == 1 &&
        current.layoutFeatures.contains(chapter.layoutFeatures.single) &&
        range != null &&
        FlowTextIndex(current).textFor(range) != null;
  }
}

/// 先校验整章的文字、图像与定位规则，再向阅读器提供固定版式预览入口。
class FixedPageLayout extends EpubLayoutPreview {
  FixedPageLayout._(
    this.chapter,
    this.size,
    this._lines, [
    this._image,
    this._columns = false,
  ]) : _layers = null;

  FixedPageLayout._layered(this.chapter, this.size, this._layers)
    : _image = null,
      _columns = false,
      _lines = const [];

  static const _paper = Color(0xffffffff);
  final List<_Layer>? _layers;
  final bool _columns;
  final FlowBlock? _image;
  bool get canPair =>
      _lines.isEmpty &&
      _image != null &&
      _image.imageMediaType != 'image/svg+xml';
  @override
  final FlowChapter chapter;
  final Size size;
  final List<_Paragraph> _lines;

  /// 点击留白时也能参考最近的正文。字号来自排版数据，与截屏字形高度无关。
  double? fontSizeNear(Offset point) {
    double? result;
    var nearest = double.infinity;
    for (final line in _lines) {
      if (line.range == null) continue;
      final local = point - line.origin;
      for (final box in line.hits) {
        final dx = local.dx - local.dx.clamp(box.left, box.right);
        final dy = local.dy - local.dy.clamp(box.top, box.bottom);
        final distance = dx * dx + dy * dy;
        if (distance < nearest) {
          nearest = distance;
          result = line.span.style?.fontSize;
        }
      }
    }
    return result;
  }

  static FixedPageLayout? parse(FlowChapter chapter) => _parse(chapter);

  /// 叠图样式解析和图文可见性检查异步完成，其他页面同步决定入口。
  static FutureOr<FixedPageLayout?> prepare(FlowChapter chapter) {
    if (chapter.fixedLayoutHtml != null &&
        chapter.blocks.length > 1 &&
        chapter.blocks.length <= fixedLayerLimit &&
        chapter.blocks.every((block) => _layerImage(block) != null)) {
      return _prepareLayers(chapter);
    }
    final layout = _parse(chapter, allowIllustration: true);
    if (layout == null || layout._image == null || layout._lines.isEmpty) {
      return layout;
    }
    return layout._columns
        ? _checkIllustration(layout)
        : _checkCaptions(layout);
  }

  static FixedPageLayout? _parse(
    FlowChapter chapter, {
    bool allowIllustration = false,
  }) {
    final source = chapter.fixedLayoutHtml ?? chapter.transitionalHtml;
    if (source == null ||
        source.length > 256 * 1024 ||
        chapter.layoutFeatures.length != 1 ||
        !chapter.layoutFeatures.contains(FlowLayoutFeature.fixedLayout)) {
      return null;
    }
    final document = html.parse(source);
    final body = document.body;
    final columns = body?.children.singleOrNull?.localName == 'section';
    if (columns && document.documentElement?.attributes['dir'] == 'ltr') {
      document.documentElement!.attributes.remove('dir');
    }
    final meta = document.head?.querySelectorAll('meta[name="viewport"]');
    if (body == null ||
        body.children.isEmpty ||
        body.children.length > 256 ||
        body.attributes.containsKey('style') ||
        document.documentElement?.attributes.containsKey('style') == true ||
        document.querySelector('[dir], [hidden]') != null ||
        body.nodes.whereType<dom.Text>().any(
          (node) => node.data.trim().isNotEmpty,
        ) ||
        document.querySelector('link, script, base') != null ||
        meta == null ||
        meta.length != 1) {
      return null;
    }
    final dimensions = _pairs(meta.single.attributes['content'], ',', '=');
    if (dimensions == null || dimensions.length != 2) return null;
    final width = parseFlowCssNumber(dimensions['width'] ?? '');
    final height = parseFlowCssNumber(dimensions['height'] ?? '');
    if (width == null ||
        height == null ||
        width < 1 ||
        height < 1 ||
        width > 100000 ||
        height > 100000) {
      return null;
    }

    if (columns) {
      if (chapter.fixedLayoutHtml == null ||
          (!allowIllustration && body.querySelector('img') != null)) {
        return null;
      }
      return _columnLayout(document, chapter, Size(width, height));
    }
    if (body.children.length == 1 &&
        (body.querySelector('img, svg') != null ||
            body.children.single.localName == 'div')) {
      final wrapper = body.children.single;
      final wrapped = wrapper.localName == 'div';
      if (wrapped &&
          wrapper.children.isEmpty &&
          chapter.fixedLayoutHtml != null &&
          chapter.text.isEmpty &&
          chapter.blocks.isEmpty &&
          fixedBlankStyleFits(document, width, height)) {
        return FixedPageLayout._(chapter, Size(width, height), const []);
      }
      if (wrapped &&
          (wrapper.children.isEmpty ||
              wrapper.nodes.whereType<dom.Text>().any(
                (node) => node.data.trim().isNotEmpty,
              ) ||
              wrapper.attributes.keys.any(
                (key) => !const {'id', 'class', 'epub:type'}.contains(key),
              ))) {
        return null;
      }
      final element = wrapped ? wrapper.children.first : wrapper;
      final grouped = wrapped && element.localName == 'div';
      final mixed = wrapped && wrapper.children.length > 1;
      final cover = mixed && wrapper.children[1].localName == 'h1';
      if (grouped || mixed) {
        if (chapter.text.length > 16384 ||
            document.querySelector('[aria-hidden], [inert]') != null ||
            (!grouped && element.localName != 'img') ||
            wrapper.children.length > 33 ||
            width != width.toInt() ||
            height != height.toInt()) {
          return null;
        }
        if (cover &&
            (wrapper.attributes['epub:type'] != 'cover' ||
                wrapper.children.length != 3 ||
                grouped)) {
          return null;
        }
      }
      // 只使用同一份原文转换出的图片，不根据原文再次取资源。
      if (chapter.fixedLayoutHtml == null ||
          chapter.blocks.length !=
              (wrapped ? wrapper.children.length - (cover ? 1 : 0) : 1) ||
          (!mixed && !grouped && chapter.text.trim().isNotEmpty) ||
          [document.documentElement!, body].any(
            (node) => node.attributes.keys.any(
              (key) => key.toString().startsWith('on'),
            ),
          )) {
        return null;
      }
      if (grouped) {
        return _styledLayout(document, wrapper, chapter, width, height);
      }
      var block = chapter.blocks.first;
      if (element.localName == 'svg' &&
          wrapped &&
          block.kind == FlowBlockKind.group) {
        if (block.children.length != 1 || block.background != null) return null;
        block = block.children.single;
      }
      final bytes = block.imageBytes;
      if (block.kind != FlowBlockKind.image ||
          bytes == null ||
          bytes.isEmpty ||
          width * height > 40000000) {
        return null;
      }
      if (element.localName == 'svg') {
        if (!_fitsSvg(document, element, block, width, height)) return null;
        return FixedPageLayout._(chapter, Size(width, height), const [], block);
      }
      final src = Uri.tryParse(element.attributes['src']?.trim() ?? '');
      if (element.localName != 'img' ||
          src == null ||
          src.hasScheme ||
          src.hasAuthority ||
          src.path.isEmpty ||
          src.path.startsWith('/') ||
          element.attributes.keys.any(
            (key) =>
                !const {'src', 'alt', 'title', 'class', 'id'}.contains(key),
          ) ||
          (!mixed && !fixedImageStyleFits(document, width, height))) {
        return null;
      }
      // 先核对静态位图头，带文字的底图再由 prepare 异步检查。
      final info = switch (bytes.first) {
        0xff => image.JpegDecoder().startDecode(bytes),
        0x89 => image.PngDecoder().startDecode(bytes),
        _ => null,
      };
      if (info == null ||
          info.numFrames != 1 ||
          info.width != width ||
          info.height != height) {
        return null;
      }
      if (mixed) {
        if (!allowIllustration) return null;
        return _styledLayout(
          document,
          wrapper,
          chapter,
          width,
          height,
          image: block,
        );
      }
      return FixedPageLayout._(chapter, Size(width, height), const [], block);
    }

    if (document.querySelector('style') != null) return null;
    return _textLayout(chapter, width, height, body.children);
  }

  static FixedPageLayout? _styledLayout(
    dom.Document document,
    dom.Element wrapper,
    FlowChapter chapter,
    double width,
    double height, {
    FlowBlock? image,
  }) {
    final first = wrapper.children.first;
    final elements = wrapper.children.skip(1);
    final heading = image != null && elements.first.localName == 'h1';
    if (elements.skip(heading ? 1 : 0).any((e) => e.localName != 'p')) {
      return null;
    }
    if (image == null) {
      final group = chapter.blocks.first;
      if (wrapper.children.length > 2 ||
          first.children.isEmpty ||
          first.children.length > 32 ||
          first.children.any((e) => e.localName != 'p') ||
          first.attributes.keys.any(
            (k) => !const {'id', 'class'}.contains(k),
          ) ||
          first.nodes.whereType<dom.Text>().any(
            (e) => e.data.trim().isNotEmpty,
          ) ||
          group.kind != FlowBlockKind.group ||
          group.background != null ||
          group.children.length != first.children.length) {
        return null;
      }
    }
    final styles = fixedPageTextStyles(
      document,
      wrapper,
      width,
      height,
      hasEmbeddedFonts: chapter.embeddedFonts.isNotEmpty,
    );
    if (styles == null) return null;
    return _textLayout(
      chapter,
      width,
      height,
      [if (image == null) ...first.children, ...elements],
      image: image,
      styles: styles,
      blocks: [
        if (image == null) ...chapter.blocks.first.children,
        ...chapter.blocks.skip(1),
      ],
      group: image == null ? first : null,
    );
  }

  static FixedPageLayout? _textLayout(
    FlowChapter chapter,
    double width,
    double height,
    Iterable<dom.Element> paragraphs, {
    FlowBlock? image,
    Map<dom.Element, Map<String, String>>? styles,
    List<FlowBlock>? blocks,
    dom.Element? group,
  }) {
    final index = FlowTextIndex(chapter);
    final lines = <_Paragraph>[];
    final occupied = <Rect>[];
    // 纯文字沿用单行参考字形。图文页按作者指定的宽度换行并逐行计算命中范围。
    const textStyle = TextStyle(fontSize: 16, color: Color(0xff151515));
    var offset = 0;
    var blockIndex = 0;
    double? nextTop;
    for (final element in paragraphs) {
      final heading = styles != null && element.localName == 'h1';
      final nested = group != null && element.parent == group;
      if ((!heading && element.localName != 'p') ||
          element.children.isNotEmpty) {
        return null;
      }
      final style = styles == null
          ? _pairs(element.attributes['style'], ';', ':')
          : styles[nested ? group : element];
      if (style == null ||
          style['position'] != 'absolute' ||
          (styles == null && style.length != 3)) {
        return null;
      }
      final x = _coordinate(style['left']);
      final y = nested && nextTop != null ? nextTop : _coordinate(style['top']);
      if (x == null || y == null || x >= width || y >= height) return null;

      // 保留源码顺序。即使文字重复，命中也直接取对应段落的范围。
      final text = element.text.trim();
      if (styles != null && (text.contains('  ') || text.contains('\t'))) {
        return null;
      }
      if (text.contains('\n') || text.contains('\r')) return null;
      final normalized = FlowTextIndex.normalize(text);
      if (normalized.isEmpty ||
          (heading
              ? chapter.title != text
              : !index.text.startsWith(normalized, offset))) {
        return null;
      }
      double? wrap;
      var align = TextAlign.left;
      var font = textStyle;
      if (styles != null) {
        if (element.attributes.keys.any(
          (key) => !const {'class', 'id'}.contains(key),
        )) {
          return null;
        }
        List<String>? families;
        if (!heading) {
          var block = blocks![blockIndex++];
          if (block.kind == FlowBlockKind.group) {
            if (block.children.length != 1 || block.background != null) {
              return null;
            }
            block = block.children.single;
          }
          if (block.kind != FlowBlockKind.paragraph ||
              FlowTextIndex.normalize(block.text) != normalized) {
            return null;
          }
          // 转换器将内嵌字体改写为按内容摘要注册的族名，不能再按 CSS 原名匹配系统字体。
          families = block.fontFamilies;
        }
        final overlay = _overlayText(style);
        if (overlay == null || x + overlay.width > width) return null;
        // 分组正文没有底图，白字在固定白底上一定不可见。
        if (image == null && overlay.font.color == _paper) return null;
        wrap = overlay.width;
        font = heading
            ? overlay.font.copyWith(fontWeight: FontWeight.bold)
            : overlay.font;
        if (families != null && families.isNotEmpty) {
          font = font.copyWith(
            fontFamily: families.first,
            fontFamilyFallback: families.skip(1).toList(),
          );
        }
        align = overlay.align;
      }
      final span = TextSpan(text: text, style: font);
      final painter = TextPainter(
        text: span,
        textDirection: TextDirection.ltr,
        textAlign: align,
      );
      late final List<Rect> hits;
      try {
        painter.layout(minWidth: wrap ?? 0, maxWidth: wrap ?? double.infinity);
        if (wrap != null) {
          // 选区包含换行处的尾随空格，右对齐时可能越过栏宽。按实际行宽计算命中区域。
          hits = [
            for (final line in painter.computeLineMetrics())
              if (line.width > 0)
                Rect.fromLTWH(
                  line.left,
                  line.baseline - line.ascent,
                  line.width,
                  line.height,
                ),
          ];
          if (hits.isEmpty ||
              hits.any((r) => r.left < 0 || r.right > painter.width)) {
            return null;
          }
        } else {
          hits = [Offset.zero & painter.size];
        }
        final box = Offset(x, y) & painter.size;
        if (box.isEmpty ||
            box.right > width ||
            box.bottom > height ||
            occupied.any(box.overlaps)) {
          return null;
        }
        occupied.add(box);
        if (nested) {
          final margin = styles![element]?['margin'];
          if (margin == null) return null;
          final gap = _coordinate(margin.split(' ').last);
          if (gap == null) return null;
          nextTop = box.bottom + gap;
        }
      } finally {
        painter.dispose();
      }
      // 首个标题由 EPUB 转换器提取为章节标题，不占用正文坐标。
      final end = heading ? offset : offset + normalized.length;
      final range = heading ? null : index.range(offset, end);
      offset = end;
      lines.add((
        origin: Offset(x, y),
        span: span,
        range: range,
        width: wrap,
        align: align,
        hits: hits,
      ));
    }
    if (offset != index.end) return null;
    return FixedPageLayout._(chapter, Size(width, height), lines, image);
  }

  @override
  bool get canSelect => _lines.isNotEmpty;

  @override
  Future<reading.TextOffsetLocator?> show(
    BuildContext context,
    FlowReadingSession session,
  ) => showFixedPagePreview(context, this, session: session);

  // 用屏幕逻辑像素检查相邻文字，缩放只改变误触保护距离，不扩展真实命中范围。
  bool _ambiguous(_Paragraph line, Offset local, RenderBox render) {
    final scale =
        (render.localToGlobal(const Offset(1, 0)) -
                render.localToGlobal(Offset.zero))
            .distance;
    if (!scale.isFinite || scale <= 0) return true;
    final point = line.origin + local;
    final radius = 4 / scale;
    for (final other in _lines) {
      if (identical(other.range, line.range)) continue;
      final relative = point - other.origin;
      if (other.hits.any((box) => box.inflate(radius).contains(relative))) {
        return true;
      }
    }
    return false;
  }

  Widget buildPage(
    ValueChanged<reading.TextRange> onHit, {
    VoidCallback? onFailure,
    VoidCallback? onAmbiguous,
    GlobalKey? selectionKey,
  }) => FittedBox(
    fit: BoxFit.contain,
    child: SizedBox.fromSize(
      size: size,
      child: ColoredBox(
        color: _paper,
        child: Stack(
          key: selectionKey,
          children: [
            if (_layers case final frames?)
              Positioned.fill(child: _LayerCanvas(frames, onFailure)),
            if (_image case final block?)
              Positioned.fill(
                child: block.imageMediaType == 'image/svg+xml'
                    ? ReaderImage(
                        bytes: block.imageBytes!,
                        mediaType: block.imageMediaType,
                        intrinsicWidth: size.width,
                        intrinsicHeight: size.height,
                        maxWidth: size.width,
                        maxHeight: size.height,
                      )
                    : Image.memory(
                        block.imageBytes!,
                        fit: BoxFit.contain,
                        semanticLabel: block.alternativeText,
                        errorBuilder: (_, _, _) {
                          if (onFailure != null) {
                            WidgetsBinding.instance.addPostFrameCallback(
                              (_) => onFailure(),
                            );
                          }
                          return const Icon(Icons.broken_image_outlined);
                        },
                      ),
              ),
            for (final line in _lines)
              Positioned(
                left: line.origin.dx,
                top: line.origin.dy,
                width: line.width,
                child: Builder(
                  builder: (context) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: line.range == null
                        ? null
                        : (details) {
                            final local = details.localPosition;
                            if (!line.hits.any((box) => box.contains(local))) {
                              return;
                            }
                            final render =
                                context.findRenderObject() as RenderBox;
                            if (_ambiguous(line, local, render)) {
                              onAmbiguous?.call();
                              return;
                            }
                            onHit(line.range!);
                          },
                    child: RichText(
                      text: line.span,
                      textAlign: line.align,
                      textDirection: TextDirection.ltr,
                      selectionRegistrar: selectionKey == null
                          ? null
                          : SelectionContainer.maybeOf(context),
                      selectionColor:
                          DefaultSelectionStyle.of(context).selectionColor ??
                          Theme.of(context).colorScheme.primary
                              .withValues(alpha: 0.35),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  /// 只修正长按落点。单点定位仍要求命中原始行框。
  Offset? wordPoint(RenderBox page, Offset global, VoidCallback onAmbiguous) {
    final local = page.globalToLocal(global);
    final scale =
        (page.localToGlobal(const Offset(1, 0)) -
                page.localToGlobal(Offset.zero))
            .distance;
    if (!scale.isFinite || scale <= 0) return null;
    Offset? target;
    var nearest = double.infinity;
    var tied = false;
    for (final line in _lines) {
      for (final hit in line.hits) {
        final box = hit.shift(line.origin);
        final dx = local.dx - local.dx.clamp(box.left, box.right);
        final dy = local.dy - local.dy.clamp(box.top, box.bottom);
        final distance = Offset(dx, dy).distance * scale;
        if (distance > (box.height * scale / 2).clamp(8.0, 14.0)) continue;
        if (distance < nearest) {
          tied = nearest - distance < 1;
          nearest = distance;
          final x =
              box.center.dx +
              (local.dx - box.center.dx).clamp(
                -box.width * .49,
                box.width * .49,
              );
          target = Offset(x, box.center.dy);
          if (distance == 0) return global;
        } else if (distance - nearest < 1) {
          tied = true;
        }
      }
    }
    if (tied) {
      onAmbiguous();
      return null;
    }
    return target == null ? null : page.localToGlobal(target);
  }
}

({double width, TextStyle font, TextAlign align})? _overlayText(
  Map<String, String> style,
) {
  final width = _coordinate(style['width']);
  final size = _coordinate(style['font-size']);
  final height = parseFlowCssNumber(style['line-height'] ?? '');
  final color = style['color'] ?? '';
  final family = style['font-family'];
  final families = family == null ? null : parseFlowCssFontFamilies(family);
  final align = switch (style['text-align']) {
    null || 'left' => TextAlign.left,
    'right' => TextAlign.right,
    'center' => TextAlign.center,
    _ => null,
  };
  if (style['margin'] == null ||
      width == null ||
      width <= 0 ||
      size == null ||
      size < 1 ||
      size > 256 ||
      height == null ||
      height < 1 ||
      height > 4 ||
      align == null ||
      !RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(color) ||
      family != null && families == null) {
    return null;
  }
  return (
    width: width,
    align: align,
    font: TextStyle(
      fontSize: size,
      height: height,
      color: Color(0xff000000 | int.parse(color.substring(1), radix: 16)),
      fontFamily: families?.first,
      fontFamilyFallback: families?.skip(1).toList(),
    ),
  );
}

// 只绘制已校验的语义图片块。原 SVG 用于排除空页、交互内容和不明确的外层布局。
bool _fitsSvg(
  dom.Document document,
  dom.Element svg,
  FlowBlock block,
  double width,
  double height,
) {
  final w = block.imageWidth;
  final h = block.imageHeight;
  if (block.imageMediaType != 'image/svg+xml' ||
      w == null ||
      h == null ||
      !w.isFinite ||
      !h.isFinite ||
      w <= 0 ||
      h <= 0 ||
      svg.attributes.keys.any(
        (key) => !const {
          'xmlns',
          'xmlns:xlink',
          'version',
          'width',
          'height',
          'viewBox',
          'class',
          'id',
          'image-rendering',
          'shape-rendering',
          'color-rendering',
          'text-rendering',
        }.contains(key.toString()),
      )) {
    return false;
  }
  final box = svg.attributes['viewBox']
      ?.trim()
      .split(RegExp(r'[\s,]+'))
      .map(parseFlowCssNumber)
      .toList();
  if (box == null ||
      box.length != 4 ||
      box.contains(null) ||
      box[2]! <= 0 ||
      box[3]! <= 0 ||
      (box[2]! * height / box[3]! - width).abs() > 0.5) {
    return false;
  }
  var hasContent = false;
  for (final node in [svg, ...svg.querySelectorAll('*')]) {
    if (node.attributes.keys.any((k) => k.toString().startsWith('on')) ||
        node.attributes.containsKey('display') ||
        node.attributes.containsKey('visibility') ||
        node.attributes.containsKey('opacity') ||
        node.attributes.containsKey('mask') ||
        node.attributes.containsKey('filter')) {
      return false;
    }
    final inline = node.attributes['style'];
    if (inline != null && (node.localName != 'path' || !_paintOnly(inline))) {
      return false;
    }
    if (node == svg) continue;
    switch (node.localName) {
      case 'style':
        if (node.parent != svg || node.attributes.containsKey('media')) {
          return false;
        }
        final css = node.text.trim();
        final rule = RegExp(r'\.[\w-]+\s*\{([^{}]*)\}\s*');
        for (var i = 0; i < css.length;) {
          final match = rule.matchAsPrefix(css, i);
          if (match == null || !_paintOnly(match[1]!)) return false;
          i = match.end;
        }
      case 'defs' || 'clipPath' || 'title' || 'desc' || 'g' || 'tspan':
        continue;
      case 'image' ||
          'text' ||
          'path' ||
          'rect' ||
          'circle' ||
          'polygon' ||
          'ellipse' ||
          'line' ||
          'polyline':
        if (node.localName == 'text' && node.text.trim().isEmpty) continue;
        var parent = node.parent;
        while (parent?.localName == 'g') {
          parent = parent?.parent;
        }
        if (parent == svg) hasContent = true;
      default:
        return false;
    }
  }
  if (!hasContent) return false;
  // 导出工具会分别舍入点数与像素，允许适配后不足半个像素的误差。
  if ((w * height / h - width).abs() > 0.5) return false;
  if (document.head?.querySelector('style') == null &&
      (w != width || h != height)) {
    return false;
  }
  return fixedImageStyleFits(document, width, height, svg: svg);
}

bool _paintOnly(String declarations) {
  for (final raw in declarations.split(';')) {
    if (raw.trim().isEmpty) continue;
    final pair = raw.split(':');
    if (pair.length != 2) return false;
    final property = pair.first.trim();
    final value = pair.last.trim();
    if (property == 'fill-opacity' && value == '1') continue;
    if (!const {
          'fill',
          'fill-rule',
          'stroke',
          'font-family',
          'font-size',
          'letter-spacing',
          'word-spacing',
        }.contains(property) ||
        !RegExp(r'^[a-zA-Z0-9_#.,%() -]+$').hasMatch(value) ||
        value.toLowerCase().contains('url')) {
      return false;
    }
  }
  return true;
}

double? _coordinate(String? value) {
  final length = parseFlowCssLength(value ?? '');
  return length?.unit == FlowLengthUnit.pixels ? length!.value : null;
}

Map<String, String>? _pairs(
  String? source,
  String separator,
  String delimiter,
) {
  if (source == null) return null;
  final result = <String, String>{};
  for (final token in source.split(separator)) {
    if (token.trim().isEmpty) continue;
    final pair = token.split(delimiter);
    if (pair.length != 2) return null;
    final key = pair.first.trim().toLowerCase();
    if (result.containsKey(key)) return null;
    result[key] = pair.last.trim().toLowerCase();
  }
  return result;
}
