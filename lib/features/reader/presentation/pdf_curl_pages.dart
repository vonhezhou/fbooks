import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/comic_curl_pages.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:flutter/painting.dart';
import 'package:pdfrx/pdfrx.dart';

// 直接渲染目标页，避免临时移动可见 viewer 并误写阅读进度。
Future<CurlTurnPages> preparePdfCurlPages({
  required PdfDocument document,
  required int currentPage,
  required int targetPage,
  required Size size,
  required double pixelRatio,
  required PdfReadingPreferences preferences,
  required Color background,
  ui.Image? currentImage,
}) async {
  final ratio = comicCurlPixelRatio(size, pixelRatio);
  final images = <ui.Image>[];
  Future<ui.Image> render(int pageNumber) async {
    final first = preferences.doublePage
        ? (pageNumber - 1) ~/ 2 * 2
        : pageNumber - 1;
    final pages = document.pages
        .skip(first)
        .take(preferences.doublePage ? 2 : 1)
        .toList();
    final gap = preferences.pageGap;
    final width =
        pages.fold<double>(0, (sum, page) => sum + page.width) +
        gap * (pages.length - 1);
    final height = pages.fold<double>(
      0,
      (height, page) => math.max(height, page.height),
    );
    final scale = preferences.fit == PdfPageFit.width
        ? size.width / (width + 2 * gap)
        : math.min(
            size.width / (width + 2 * gap),
            size.height / (height + 2 * gap),
          );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    var x = (size.width - width * scale) / 2;
    final top = preferences.fit == PdfPageFit.width
        ? gap * scale
        : (size.height - height * scale) / 2;
    try {
      for (final page in pages) {
        final destination = Rect.fromLTWH(
          x,
          top + (height - page.height) * scale / 2,
          page.width * scale,
          page.height * scale,
        );
        final visible = destination.intersect(Offset.zero & size);
        if (visible.isEmpty) {
          x += (page.width + gap) * scale;
          continue;
        }
        if (preferences.pageShadow) {
          const shadow = BoxShadow(
            color: Color(0x42000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          );
          canvas.drawRect(destination.shift(shadow.offset), shadow.toPaint());
        }
        // 宽度适配时只请求可见裁片，长纸张也不会生成超大纹理。
        final rendered = await page.render(
          x: ((visible.left - destination.left) * ratio).round(),
          y: ((visible.top - destination.top) * ratio).round(),
          width: math.max(1, (visible.width * ratio).ceil()),
          height: math.max(1, (visible.height * ratio).ceil()),
          fullWidth: page.width * scale * ratio,
          fullHeight: page.height * scale * ratio,
          backgroundColor: 0xFFFFFFFF,
        );
        if (rendered == null) throw StateError('Unable to render PDF page');
        ui.Image? image;
        try {
          image = await rendered.createImage();
          canvas.drawImageRect(
            image,
            Rect.fromLTWH(
              0,
              0,
              image.width.toDouble(),
              image.height.toDouble(),
            ),
            visible,
            Paint()..filterQuality = FilterQuality.medium,
          );
        } finally {
          image?.dispose();
          rendered.dispose();
        }
        x += (page.width + gap) * scale;
      }
      final picture = recorder.endRecording();
      try {
        return picture.toImageSync(
          (size.width * ratio).ceil(),
          (size.height * ratio).ceil(),
        );
      } finally {
        picture.dispose();
      }
    } finally {
      if (recorder.isRecording) recorder.endRecording().dispose();
    }
  }

  try {
    images.add(currentImage ?? await render(currentPage));
    images.add(await render(targetPage));
    if (!preferences.doublePage) {
      final pages = CurlTurnPages(current: images[0], target: images[1]);
      images.clear();
      return pages;
    }
    final faces = <ui.Image>[];
    try {
      final ordered = targetPage > currentPage ? images : images.reversed;
      for (final image in ordered) {
        for (var half = 0; half < 2; half++) {
          final width = image.width ~/ 2;
          final recorder = ui.PictureRecorder();
          Canvas(recorder).drawImageRect(
            image,
            Rect.fromLTWH(
              (half * width).toDouble(),
              0,
              width.toDouble(),
              image.height.toDouble(),
            ),
            Rect.fromLTWH(0, 0, width.toDouble(), image.height.toDouble()),
            Paint(),
          );
          final picture = recorder.endRecording();
          try {
            faces.add(picture.toImageSync(width, image.height));
          } finally {
            picture.dispose();
          }
        }
      }
      final pages = CurlTurnPages.spread(faces);
      faces.clear();
      return pages;
    } finally {
      for (final face in faces) {
        face.dispose();
      }
    }
  } finally {
    for (final image in images) {
      image.dispose();
    }
  }
}
