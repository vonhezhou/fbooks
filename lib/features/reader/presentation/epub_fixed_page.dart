import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/reading_locator.dart' as reading;
import 'package:fbooks/features/reader/presentation/epub_fixed_image_style.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:image/image.dart' as image;

/// 预览期间只变换画布。关闭或不支持时返回空值，原阅读会话不发起跳转。
Future<reading.TextOffsetLocator?> showFixedPagePreview(
  BuildContext context,
  FixedPageLayout layout,
) async {
  final chapter = layout.chapter;
  final navigator = Navigator.of(context);
  late final MaterialPageRoute<reading.TextOffsetLocator> route;
  final page = layout.buildPage((range) {
    if (!route.isCurrent) return;
    navigator.pop(
      reading.TextOffsetLocator(
        chapterIndex: chapter.index,
        offset: 0,
        chapterId: range.chapterKey,
        textRange: range,
      ),
    );
  });

  var reset = 0;
  route = MaterialPageRoute(
    fullscreenDialog: true,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => Scaffold(
        appBar: AppBar(
          leading: const CloseButton(),
          title: Text(
            chapter.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              tooltip: AppLocalizations.of(context).resetZoom,
              onPressed: () => update(() => reset++),
              icon: const Icon(Icons.center_focus_strong),
            ),
          ],
        ),
        body: SafeArea(
          child: SizedBox.expand(
            child: LayoutBuilder(
              builder: (context, constraints) => InteractiveViewer(
                // 旋转或调整窗口后按新视口重新适配，避免旧平移把文字移出画面。
                key: ValueKey((constraints.biggest, reset)),
                minScale: 1,
                maxScale: 4,
                child: page,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return navigator.push(route);
}

/// 限定绝对定位纯文字或整页单图。先校验整章，再向阅读器提供预览入口。
class FixedPageLayout {
  FixedPageLayout._(this.chapter, this.size, this._lines, [this._image]);
  final FlowBlock? _image;
  final FlowChapter chapter;
  final Size size;
  final List<({Offset origin, TextSpan span, reading.TextRange range})> _lines;

  static FixedPageLayout? parse(FlowChapter chapter) {
    final source = chapter.fixedLayoutHtml ?? chapter.transitionalHtml;
    if (source == null ||
        source.length > 256 * 1024 ||
        chapter.layoutFeatures.length != 1 ||
        !chapter.layoutFeatures.contains(FlowLayoutFeature.fixedLayout)) {
      return null;
    }
    final document = html.parse(source);
    final body = document.body;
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

    if (body.children.length == 1 && body.querySelector('img') != null) {
      final wrapper = body.children.single;
      final wrapped = wrapper.localName == 'div';
      if (wrapped &&
          (wrapper.children.length != 1 ||
              wrapper.text.trim().isNotEmpty ||
              wrapper.attributes.keys.any(
                (key) => !const {'id', 'class', 'epub:type'}.contains(key),
              ))) {
        return null;
      }
      final element = wrapped ? wrapper.children.single : wrapper;
      final src = Uri.tryParse(element.attributes['src']?.trim() ?? '');
      // 只使用同一份原文转换出的图片，不根据 src 再次取资源。
      if (element.localName != 'img' ||
          chapter.fixedLayoutHtml == null ||
          chapter.blocks.length != 1 ||
          chapter.text.trim().isNotEmpty ||
          src == null ||
          src.hasScheme ||
          src.hasAuthority ||
          src.path.isEmpty ||
          src.path.startsWith('/') ||
          element.attributes.keys.any(
            (key) =>
                !const {'src', 'alt', 'title', 'class', 'id'}.contains(key),
          ) ||
          [document.documentElement!, body].any(
            (node) => node.attributes.keys.any(
              (key) => key.toString().startsWith('on'),
            ),
          )) {
        return null;
      }
      final block = chapter.blocks.single;
      final bytes = block.imageBytes;
      if (block.kind != FlowBlockKind.image ||
          bytes == null ||
          bytes.isEmpty ||
          width * height > 40000000 ||
          !fixedImageStyleFits(document, width, height)) {
        return null;
      }
      // 只读静态位图头，实际解码交给预览页。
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
      return FixedPageLayout._(chapter, Size(width, height), const [], block);
    }

    if (document.querySelector('style') != null) return null;
    final index = FlowTextIndex(chapter);
    final lines = <({Offset origin, TextSpan span, reading.TextRange range})>[];
    final occupied = <Rect>[];
    // 只验证单行、从左到右的参考字形，排版和命中共用同一份样式。
    const textStyle = TextStyle(fontSize: 16, color: Color(0xff151515));
    var offset = 0;
    for (final element in body.children) {
      if (element.localName != 'p' || element.children.isNotEmpty) return null;
      final style = _pairs(element.attributes['style'], ';', ':');
      if (style == null ||
          style.length != 3 ||
          style['position'] != 'absolute') {
        return null;
      }
      final x = _coordinate(style['left']);
      final y = _coordinate(style['top']);
      if (x == null || y == null || x >= width || y >= height) return null;

      // 保留源码顺序。即使文字重复，命中也直接取对应段落的范围。
      final text = element.text.trim();
      if (text.contains('\n') || text.contains('\r')) return null;
      final normalized = FlowTextIndex.normalize(text);
      if (normalized.isEmpty || !index.text.startsWith(normalized, offset)) {
        return null;
      }
      final span = TextSpan(text: text, style: textStyle);
      final painter = TextPainter(text: span, textDirection: TextDirection.ltr);
      try {
        painter.layout();
        final box = Offset(x, y) & painter.size;
        if (box.isEmpty ||
            box.right > width ||
            box.bottom > height ||
            occupied.any(box.overlaps)) {
          return null;
        }
        occupied.add(box);
      } finally {
        painter.dispose();
      }
      final end = offset + normalized.length;
      final range = index.range(offset, end);
      offset = end;
      lines.add((origin: Offset(x, y), span: span, range: range));
    }
    if (offset != index.end) return null;
    return FixedPageLayout._(chapter, Size(width, height), lines);
  }

  bool canNavigate(FlowChapter? current, reading.TextOffsetLocator target) {
    final range = target.textRange;
    return _image == null &&
        current != null &&
        current.index == chapter.index &&
        target.chapterIndex == current.index &&
        current.layoutFeatures.length == 1 &&
        current.layoutFeatures.contains(FlowLayoutFeature.fixedLayout) &&
        range != null &&
        FlowTextIndex(current).textFor(range) != null;
  }

  Widget buildPage(ValueChanged<reading.TextRange> onHit) => FittedBox(
    fit: BoxFit.contain,
    child: SizedBox.fromSize(
      size: size,
      child: ColoredBox(
        color: const Color(0xffffffff),
        child: Stack(
          children: [
            if (_image case final block?)
              Positioned.fill(
                child: Image.memory(
                  block.imageBytes!,
                  fit: BoxFit.contain,
                  semanticLabel: block.alternativeText,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.broken_image_outlined),
                ),
              ),
            for (final line in _lines)
              Positioned(
                left: line.origin.dx,
                top: line.origin.dy,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onHit(line.range),
                  child: RichText(
                    text: line.span,
                    textDirection: TextDirection.ltr,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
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
