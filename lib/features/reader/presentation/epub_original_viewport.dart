import 'dart:convert';

import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:flutter/services.dart';

/// 通道只传入 UTF-16 偏移，WebKit 的 JS 数字通常由平台解码为 double。
Future<OriginalViewport?> readOriginalViewport(
  MethodChannel channel, {
  int? seek,
}) async {
  final value = await channel
      .invokeMethod<Object>('position', seek ?? -1)
      .timeout(const Duration(seconds: 2));
  // Android 以 JSON 返回，Apple 直接返回平台数组。缺失或损坏的响应保留旧位置。
  final Object? result;
  try {
    result = value is String ? jsonDecode(value) : value;
  } on FormatException {
    return null;
  }
  if (result case [String body, num start, num x, num y, num width, num height]
      when start >= 0 &&
          start < body.length &&
          start == start.truncate() &&
          width > 0 &&
          height > 0 &&
          x.isFinite &&
          y.isFinite) {
    return (
      body: body,
      start: start.toInt(),
      scroll: (x, y),
      size: (width, height),
    );
  }
  return null;
}
