part of 'epub_fixed_page.dart';

/// 对比绘制前后每行命中框内的像素，避免把底图花纹本身当成文字。
Future<FixedPageLayout?> _checkCaptions(FixedPageLayout layout) async {
  final size = layout.size;
  // 仅用于检查，最长边不超过 1536。预览仍使用原始图片。
  final scale = (1536 / size.longestSide).clamp(0.0, 1.0);
  final width = (size.width * scale).ceil();
  final height = (size.height * scale).ceil();
  ui.Codec? codec;
  ui.Image? background;
  try {
    codec = await ui.instantiateImageCodec(
      layout._image!.imageBytes!,
      targetWidth: width,
      targetHeight: height,
    );
    background = (await codec.getNextFrame()).image;
    if (background.width != width || background.height != height) return null;
    // 解码尺寸为整数，画布和命中框必须使用同一组实际比例。
    final sx = width / size.width;
    final sy = height / size.height;
    Future<Uint32List?> render(List<_Paragraph> lines) async {
      final data = await _pagePixels(
        width,
        height,
        lines,
        background: background,
        sx: sx,
        sy: sy,
      );
      return data == null ? null : Uint32List.sublistView(data);
    }

    final before = await render(const []);
    final after = await render(layout._lines);
    if (before == null || after == null) return null;
    for (final line in layout._lines) {
      for (final hit in line.hits) {
        final rect = hit.shift(line.origin);
        final left = (rect.left * sx).round().clamp(0, width);
        final right = (rect.right * sx).round().clamp(0, width);
        final top = (rect.top * sy).round().clamp(0, height);
        final bottom = (rect.bottom * sy).round().clamp(0, height);
        var visible = false;
        for (var y = top; y < bottom && !visible; y++) {
          for (var i = y * width + left; i < y * width + right; i++) {
            if (before[i] != after[i]) {
              visible = true;
              break;
            }
          }
        }
        if (!visible) return null;
      }
    }
    return layout;
  } catch (_) {
    // 解码或读回失败时保留可重排正文。
    return null;
  } finally {
    background?.dispose();
    codec?.dispose();
  }
}

// 多栏使用透明字形蒙版，普通图文页在实际底图上合成文字。
Future<ByteData?> _pagePixels(
  int width,
  int height,
  List<_Paragraph> lines, {
  ui.Image? background,
  double sx = 1,
  double sy = 1,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  if (background != null) {
    canvas
      ..drawColor(FixedPageLayout._paper, BlendMode.src)
      ..drawImage(background, Offset.zero, Paint())
      ..scale(sx, sy);
  }
  final painter = TextPainter(textDirection: TextDirection.ltr);
  try {
    for (final line in lines) {
      painter
        ..text = line.span
        ..textAlign = line.align
        ..layout(
          minWidth: line.width ?? 0,
          maxWidth: line.width ?? double.infinity,
        )
        ..paint(canvas, line.origin);
    }
  } finally {
    painter.dispose();
  }
  final picture = recorder.endRecording();
  try {
    final frame = await picture.toImage(width, height);
    try {
      return await frame.toByteData();
    } finally {
      frame.dispose();
    }
  } finally {
    picture.dispose();
  }
}
