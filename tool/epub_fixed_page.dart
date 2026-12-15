import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/reading_locator.dart' as reading;
import 'package:flutter/widgets.dart';
import 'package:html/parser.dart' as html;

// 固定版式单页实验。只接受内联绝对定位的纯文字段落，无法完整映射就回退整章。
Widget? fixedPagePreview(
  FlowChapter chapter,
  ValueChanged<reading.TextRange> onHit,
) {
  final source = chapter.transitionalHtml;
  if (source == null ||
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
      document.querySelector('style, link') != null ||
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

  final index = FlowTextIndex(chapter);
  final children = <Widget>[];
  final occupied = <Rect>[];
  // 只验证单行、从左到右的参考字形，排版和命中共用同一份样式。
  const textStyle = TextStyle(fontSize: 16, color: Color(0xff151515));
  var offset = 0;
  for (final element in body.children) {
    if (element.localName != 'p' || element.children.isNotEmpty) return null;
    final style = _pairs(element.attributes['style'], ';', ':');
    if (style == null || style.length != 3 || style['position'] != 'absolute') {
      return null;
    }
    final x = _coordinate(style['left']);
    final y = _coordinate(style['top']);
    if (x == null || y == null || x >= width || y >= height) return null;

    // 保留源码顺序。即使文字重复，命中也直接取对应段落的范围。
    final text = element.text.trim();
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
    children.add(
      Positioned(
        left: x,
        top: y,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onHit(range),
          child: RichText(text: span, textDirection: TextDirection.ltr),
        ),
      ),
    );
  }
  if (offset != index.end) return null;
  return FittedBox(
    fit: BoxFit.contain,
    child: SizedBox(
      width: width,
      height: height,
      child: ColoredBox(
        color: const Color(0xffffffff),
        child: Stack(children: children),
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
