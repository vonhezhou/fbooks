import 'dart:typed_data';

import 'package:flutter/material.dart';

/// HTML 与语义块共用的图片标记；解码失败仍保留相同装饰尺寸。
class ReaderListImageMarker extends StatelessWidget {
  const ReaderListImageMarker({
    super.key,
    required this.bytes,
    required this.size,
    required this.fallback,
    this.fallbackStyle,
  });
  final Uint8List bytes;
  final double size;
  final String fallback;
  final TextStyle? fallbackStyle;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    excludeSemantics: true,
    child: SelectionContainer.disabled(
      child: SizedBox.square(
        dimension: size,
        child: Image.memory(
          bytes,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              fallback,
              style: fallbackStyle?.copyWith(height: 1),
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ),
      ),
    ),
  );
}
