import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fbooks/features/reader/presentation/reader_svg_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 按阅读边界解码图像，保持固有布局与 SVG 视口稳定。
class ReaderImage extends StatelessWidget {
  const ReaderImage({
    super.key,
    required this.bytes,
    required this.maxWidth,
    required this.maxHeight,
    this.mediaType,
    this.intrinsicWidth,
    this.intrinsicHeight,
  });

  final Uint8List bytes;
  final String? mediaType;
  final double? intrinsicWidth;
  final double? intrinsicHeight;
  final double maxWidth;
  final double maxHeight;

  static final _rasterSizes = Expando<Future<Size>>();

  static Future<Size> rasterSize(Uint8List bytes) =>
      _rasterSizes[bytes] ??= _readRasterSize(bytes);

  static Future<Size> _readRasterSize(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      return Size(descriptor.width.toDouble(), descriptor.height.toDouble());
    } finally {
      descriptor?.dispose();
      buffer.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (mediaType != 'image/svg+xml') {
      // 调用方的显示边界同时约束解码像素，避免图文窗并行解码完整大图。
      // 至少按逻辑尺寸解码，保持 Image 的固有布局；小原图不放大。
      final ratio = math.max(1.0, MediaQuery.devicePixelRatioOf(context));
      final width = maxWidth.isFinite
          ? math.max(1, (maxWidth * ratio).ceil())
          : null;
      final height = maxHeight.isFinite
          ? math.max(1, (maxHeight * ratio).ceil())
          : null;
      final original = MemoryImage(bytes);
      if (width == null && height == null) {
        return Image(
          image: original,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
        );
      }
      return FutureBuilder<Size>(
        key: ObjectKey(bytes),
        future: rasterSize(bytes),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Icon(Icons.broken_image_outlined);
          final size = snapshot.data;
          if (size == null) return const SizedBox.shrink();
          // 保持原图固有布局；解码像素取整不能改变表格高度和分页。
          return _RasterImageLayout(
            naturalSize: size,
            child: Image(
              image: ResizeImage(
                original,
                width: width,
                height: height,
                policy: ResizeImagePolicy.fit,
              ),
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.broken_image_outlined),
            ),
          );
        },
      );
    }
    final width = intrinsicWidth ?? 300;
    final height = intrinsicHeight ?? 150;
    final scale = math.min(1.0, math.min(maxWidth / width, maxHeight / height));
    return SizedBox(
      width: width * scale,
      height: height * scale,
      child: SvgPicture(
        ReaderSvgLoader(
          bytes,
          theme: SvgTheme(
            currentColor:
                DefaultTextStyle.of(context).style.color ?? Colors.black,
          ),
        ),
        width: width * scale,
        height: height * scale,
        placeholderBuilder: (_) => const SizedBox.expand(),
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
      ),
    );
  }
}

// 保留原 Image 未指定宽高时的固有尺寸规则，包含表格使用的 intrinsic 查询。
class _RasterImageLayout extends SingleChildRenderObjectWidget {
  const _RasterImageLayout({required this.naturalSize, required super.child});
  final Size naturalSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRasterImageLayout(naturalSize);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderRasterImageLayout renderObject,
  ) {
    renderObject.naturalSize = naturalSize;
  }
}

class _RenderRasterImageLayout extends RenderProxyBox {
  _RenderRasterImageLayout(this._naturalSize);
  Size _naturalSize;
  set naturalSize(Size value) {
    if (value == _naturalSize) return;
    _naturalSize = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;
  @override
  double computeMinIntrinsicHeight(double width) => 0;
  @override
  double computeMaxIntrinsicWidth(double height) =>
      computeDryLayout(BoxConstraints.tightForFinite(height: height)).width;
  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeDryLayout(BoxConstraints.tightForFinite(width: width)).height;
  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrainSizeAndAttemptToPreserveAspectRatio(_naturalSize);
  @override
  void performLayout() {
    size = computeDryLayout(constraints);
    child?.layout(BoxConstraints.tight(size));
  }
}
