part of 'epub_fixed_page.dart';

/// 保留源码中的栏序。仅接受明确定位的栏、顺排段落和独立页码。
FixedPageLayout? _columnLayout(
  dom.Document doc,
  FlowChapter chapter,
  Size page,
) {
  final body = doc.body!;
  final section = body.children.single;
  if (chapter.text.length > 16384 ||
      page.width * page.height > 2000000 ||
      page.longestSide > 4096 ||
      page.width != page.width.toInt() ||
      page.height != page.height.toInt() ||
      section.children.length > 16 ||
      section.querySelectorAll('*').length > 256 ||
      doc.querySelector('[style], [aria-hidden], [inert], audio, video, svg') !=
          null ||
      doc.querySelectorAll('img').length > 1) {
    return null;
  }

  final styles = fixedColumnStyles(doc);
  if (styles == null) return null;
  final root = styles[body];
  if (root == null ||
      root['margin'] != '0' ||
      _coordinate(root['width']) != page.width ||
      _coordinate(root['height']) != page.height ||
      root.keys.any(
        (k) => !const {'width', 'height', 'margin', 'padding'}.contains(k),
      ) ||
      styles.containsKey(section) ||
      styles.containsKey(doc.documentElement)) {
    return null;
  }
  for (final node in [
    doc.documentElement!,
    body,
    section,
    ...section.querySelectorAll('*'),
  ]) {
    if (node.attributes.keys.any((k) => k.toString().startsWith('on'))) {
      return null;
    }
    if (node != body &&
        node != doc.documentElement &&
        node.attributes.keys.any(
          (k) => !const {'class', 'id', 'epub:type', 'src', 'alt'}.contains(k),
        )) {
      return null;
    }
    if (node.children.isNotEmpty &&
        node.nodes.whereType<dom.Text>().any((t) => t.data.trim().isNotEmpty)) {
      return null;
    }
  }
  final leaves = <FlowBlock>[];
  bool collect(FlowBlock b) {
    if (b.kind == FlowBlockKind.group) {
      return b.background == null && b.children.every(collect);
    }
    leaves.add(b);
    return true;
  }

  if (!chapter.blocks.every(collect)) return null;
  final children = section.children.toList();
  final img = section.querySelector('img');
  FlowBlock? picture;
  if (img != null) {
    if (leaves.isEmpty || leaves.first.kind != FlowBlockKind.image) return null;
    final container = children.removeAt(0);
    final frame = container.children.singleOrNull;
    final src = Uri.tryParse(img.attributes['src'] ?? '');
    if (container.localName != 'div' ||
        styles.containsKey(container) ||
        frame?.localName != 'p' ||
        frame!.children.singleOrNull != img ||
        src == null ||
        src.path.isEmpty ||
        src.hasScheme ||
        src.hasAuthority ||
        src.path.startsWith('/')) {
      return null;
    }
    for (final box in [frame, img]) {
      final s = styles[box];
      if (s == null ||
          _coordinate(s['width']) != page.width ||
          _coordinate(s['height']) != page.height ||
          s['position'] != (box == img ? 'absolute' : 'relative') ||
          s['margin'] != '0' ||
          s['z-index'] != '-2' ||
          s.containsKey('top') ||
          s.containsKey('left') ||
          (s['text-indent'] ?? '0') != '0') {
        return null;
      }
    }
    picture = leaves.removeAt(0);
    final data = picture.imageBytes;
    if (data == null ||
        data.isEmpty ||
        data.length > 8 * 1024 * 1024 ||
        picture.imageMediaType == 'image/svg+xml') {
      return null;
    }
  }
  final index = FlowTextIndex(chapter);
  final lines = <_Paragraph>[];
  var cursor = 0, blockIndex = 0;
  final occupied = <Rect>[];
  final headings = section.querySelectorAll('h3');
  final heading = headings.firstOrNull;
  // 转换器把首个标题移到章节元数据。相同样式的其他标题可提供注册后的字体名。
  final titleFont = leaves
      .where((b) => b.kind == FlowBlockKind.heading)
      .firstOrNull
      ?.fontFamilies;
  final columns = <double>{};
  for (final child in children) {
    final footer = child.localName == 'p' && child == children.last;
    if (!footer && child.localName != 'div') return null;
    final box = styles[child];
    if (box == null || box['position'] != 'absolute' || box['margin'] != '0') {
      return null;
    }
    final left = _coordinate(box['left']);
    final top = _coordinate(box['top']);
    if (left == null ||
        top == null ||
        left >= page.width ||
        top >= page.height) {
      return null;
    }
    if (!footer) {
      if (child.children.isEmpty ||
          box.keys.any(
            (k) => !const {
              'position',
              'margin',
              'padding',
              'left',
              'top',
            }.contains(k),
          )) {
        return null;
      }
      columns.add(left);
    }
    var y = top;
    for (var element in footer ? [child] : child.children) {
      if (element.localName == 'div') {
        if (styles.containsKey(element) ||
            element.children.singleOrNull?.localName != 'h3') {
          return null;
        }
        element = element.children.single;
      }
      final title = element == heading;
      final header = element.localName == 'h3';
      if ((!header && element.localName != 'p') ||
          element.children.isNotEmpty) {
        return null;
      }
      final text = element.text.trim();
      if (text.isEmpty ||
          text.length > 512 ||
          !RegExp(r'^[\x20-\x7e\u00a0-\u024f\u2010-\u2027]+$').hasMatch(text) ||
          text.contains('  ')) {
        return null;
      }
      reading.TextRange? range;
      List<String>? families;
      if (title) {
        if (chapter.title != text) return null;
        if (headings.length > 1 &&
            styles[heading]?['font-family'] ==
                styles[headings[1]]?['font-family']) {
          families = titleFont;
        }
      } else {
        if (blockIndex >= leaves.length) return null;
        final block = leaves[blockIndex++];
        final key = FlowTextIndex.normalize(text);
        if (block.kind !=
                (header ? FlowBlockKind.heading : FlowBlockKind.paragraph) ||
            key.isEmpty ||
            FlowTextIndex.normalize(block.text) != key ||
            !index.text.startsWith(key, cursor)) {
          return null;
        }
        range = index.range(cursor, cursor + key.length);
        cursor = range.end;
        families = block.fontFamilies;
      }
      final style = styles[element];
      if (style == null ||
          style['position'] != (footer ? 'absolute' : 'relative') ||
          !footer &&
              ((style['left'] ?? '0') != '0' || style.containsKey('top')) ||
          style.containsKey('height') ||
          style['z-index'] == '-2') {
        return null;
      }
      final next = _addColumnText(
        lines,
        occupied,
        page,
        Offset(left, y),
        text,
        style,
        families,
        range,
      );
      if (next == null) return null;
      y = next;
    }
  }
  if (columns.length < 2 ||
      blockIndex != leaves.length ||
      cursor != index.end ||
      cursor == 0) {
    return null;
  }
  return FixedPageLayout._(chapter, page, lines, picture, true);
}

double? _addColumnText(
  List<_Paragraph> lines,
  List<Rect> occupied,
  Size page,
  Offset origin,
  String text,
  Map<String, String> style,
  List<String>? families,
  reading.TextRange? range,
) {
  final margin = style['margin']?.split(' ');
  if (margin == null || (margin.length != 4 && style['margin'] != '0')) {
    return null;
  }
  if (margin.length == 4 && (margin[1] != '0' || margin[2] != '0')) return null;
  final top = _coordinate(margin.first);
  final inset = _coordinate(margin.last);
  final indent = style['text-indent'] ?? '0';
  final hanging = indent == '0'
      ? 0.0
      : indent.startsWith('-')
      ? _coordinate(indent.substring(1))
      : null;
  final leading = style['line-height'] ?? '';
  final percent = leading.endsWith('%')
      ? parseFlowCssNumber(leading.substring(0, leading.length - 1))
      : null;
  final spec = _overlayText({
    ...style,
    if (style['font-family'] case final family?)
      'font-family': family.replaceAll('"', ''),
    if (percent != null) 'line-height': '${percent / 100}',
  });
  if (top == null ||
      inset == null ||
      hanging == null ||
      hanging > inset ||
      spec == null ||
      origin.dx + inset + spec.width > page.width ||
      hanging != 0 && spec.align != TextAlign.left ||
      !const {'normal', 'bold'}.contains(style['font-weight'] ?? 'normal')) {
    return null;
  }
  final font = spec.font.copyWith(
    fontFamily: families?.firstOrNull,
    fontFamilyFallback: families?.skip(1).toList(),
    fontWeight: style['font-weight'] == 'bold'
        ? FontWeight.bold
        : FontWeight.normal,
  );
  var y = origin.dy + top;
  var adjustment = hanging;
  final painter = TextPainter(textDirection: TextDirection.ltr);
  try {
    // 首行向左悬挂，续行回到左外边距。每个片段保留整个段落的正文范围。
    final words = text.split(' ');
    for (int start = 0; start < words.length;) {
      if (lines.length >= 256) return null;
      final available = spec.width + adjustment;
      var end = start;
      TextSpan? span;
      Size size = Size.zero;
      while (end < words.length) {
        final candidate = TextSpan(
          text: words.sublist(start, end + 1).join(' '),
          style: font,
        );
        painter.text = candidate;
        painter.layout();
        if (painter.width > available) break;
        span = candidate;
        size = painter.size;
        end++;
      }
      if (span == null || size.isEmpty) return null;
      final dx = switch (spec.align) {
        TextAlign.center => (available - size.width) / 2,
        TextAlign.right => available - size.width,
        _ => 0.0,
      };
      final pos = Offset(origin.dx + inset - adjustment + dx, y);
      final box = pos & size;
      if (box.bottom > page.height) return null;
      lines.add((
        origin: pos,
        span: span,
        range: range,
        width: null,
        align: TextAlign.left,
        hits: [Offset.zero & size],
      ));
      y = box.bottom;
      adjustment = 0;
      start = end;
    }
    // 即使短行没有填满栏宽，也不能让相邻栏侵入段落框。
    final bounds = Rect.fromLTRB(
      origin.dx + inset - hanging,
      origin.dy + top,
      origin.dx + inset + spec.width,
      y,
    );
    if (occupied.any(bounds.overlaps)) return null;
    occupied.add(bounds);
    return y;
  } finally {
    painter.dispose();
  }
}

Future<FixedPageLayout?> _checkIllustration(FixedPageLayout layout) async {
  try {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final painter = TextPainter(textDirection: TextDirection.ltr);
    try {
      for (final line in layout._lines) {
        painter.text = line.span;
        painter.layout();
        painter.paint(canvas, line.origin);
      }
    } finally {
      painter.dispose();
    }
    final picture = recorder.endRecording();
    final width = layout.size.width.toInt();
    final height = layout.size.height.toInt();
    late final ByteData? pixels;
    try {
      final mask = await picture.toImage(width, height);
      try {
        pixels = await mask.toByteData();
      } finally {
        mask.dispose();
      }
    } finally {
      picture.dispose();
    }
    if (pixels == null) return null;
    final clear = await compute(_clearBehindText, (
      bytes: layout._image!.imageBytes!,
      width: width,
      height: height,
      mask: Uint8List.sublistView(pixels),
    ));
    return clear ? layout : null;
  } catch (_) {
    // 底图解码失败只影响预览。
    return null;
  }
}

// 仅允许文字落在近白底色上。只检查实际字形，避免把行内空白误认为文字。
bool _clearBehindText(
  ({Uint8List bytes, int width, int height, Uint8List mask}) input,
) {
  final decoder = switch (input.bytes.first) {
    0xff => image.JpegDecoder(),
    0x89 => image.PngDecoder(),
    _ => null,
  };
  final info = decoder?.startDecode(input.bytes);
  if (info == null ||
      info.numFrames != 1 ||
      info.width != input.width ||
      info.height != input.height) {
    return false;
  }
  final bitmap = decoder!.decodeFrame(0);
  if (bitmap == null ||
      bitmap.exif.imageIfd.hasOrientation &&
          bitmap.exif.imageIfd.orientation != 1) {
    return false;
  }
  for (int i = 0; i < input.width * input.height; i++) {
    if (input.mask[i * 4 + 3] == 0) continue;
    final px = bitmap.getPixel(i % input.width, i ~/ input.width);
    if (px.rNormalized < 0.90 ||
        px.gNormalized < 0.90 ||
        px.bNormalized < 0.90 ||
        px.aNormalized < 1) {
      return false;
    }
  }
  return true;
}
