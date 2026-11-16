import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// SVG 的视口在异步解码前确定，保持分页测量与最终呈现的尺寸一致。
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

  @override
  Widget build(BuildContext context) {
    if (mediaType != 'image/svg+xml') {
      return Image.memory(
        bytes,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
      );
    }
    final width = intrinsicWidth ?? 300;
    final height = intrinsicHeight ?? 150;
    final scale = math.min(1.0, math.min(maxWidth / width, maxHeight / height));
    return SizedBox(
      width: width * scale,
      height: height * scale,
      child: SvgPicture.memory(
        bytes,
        width: width * scale,
        height: height * scale,
        theme: SvgTheme(
          currentColor:
              DefaultTextStyle.of(context).style.color ?? Colors.black,
        ),
        placeholderBuilder: (_) => const SizedBox.expand(),
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
      ),
    );
  }
}
