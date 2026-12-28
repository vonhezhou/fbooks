import 'dart:convert';

import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/features/reader/presentation/page_fit.dart';
import 'package:flutter/services.dart';

/// 通道只传入 UTF-16 偏移，WebKit 的 JS 数字通常由平台解码为 double。
Future<OriginalViewport?> readOriginalViewport(
  MethodChannel channel, {
  int? seek,
}) async {
  final result = await _read(channel, 'position', seek ?? -1);
  return _viewport(result);
}

Future<Object?> _read(
  MethodChannel channel,
  String method, [
  Object? args,
]) async {
  final value = await channel
      .invokeMethod<Object>(method, args)
      .timeout(const Duration(seconds: 2));
  // Android 以 JSON 返回，Apple 直接返回平台数组。缺失或损坏的响应保留旧位置。
  final Object? result;
  try {
    result = value is String ? jsonDecode(value) : value;
  } on FormatException {
    return null;
  }
  return result;
}

Future<({String body, int start, int end})?> readOriginalSelection(
  MethodChannel channel,
) async {
  final result = await _read(channel, 'selection');
  if (result case [String body, num start, num end]
      when start >= 0 &&
          start < end &&
          end <= body.length &&
          start == start.truncate() &&
          end == end.truncate()) {
    return (body: body, start: start.toInt(), end: end.toInt());
  }
  return null;
}

enum OriginalPageAction {
  last(-2),
  previous(-1),
  scroll(0),
  paginate(1),
  next(2);

  const OriginalPageAction(this.code);
  final int code;
}

enum OriginalPageResult { applied, boundary, unavailable }

Future<OriginalPageResult> changeOriginalPage(
  MethodChannel channel,
  OriginalPageAction action,
) async {
  try {
    final result = await _read(channel, 'pagination', action.code);
    if (action == OriginalPageAction.scroll) {
      return result is List && result.length == 1 && result.single == 0
          ? OriginalPageResult.applied
          : OriginalPageResult.unavailable;
    }
    if (result case [1]) return OriginalPageResult.applied;
    if (result case [0]
        when action == OriginalPageAction.previous ||
            action == OriginalPageAction.next) {
      return OriginalPageResult.boundary;
    }
  } on Exception {
    // 通道关闭或超时时不能把失败当成章末。
  }
  return OriginalPageResult.unavailable;
}

enum OriginalTheme { book, light, gray, sepia, dark }

Future<bool> applyOriginalFontScale(MethodChannel channel, int percent) async {
  if (percent < 80 || percent > 200) return false;
  final result = await _read(channel, 'fontScale', percent);
  return result is List && result.length == 1 && result.single == percent;
}

Future<bool> applyOriginalTheme(
  MethodChannel channel,
  OriginalTheme theme,
) async {
  final result = await _read(channel, 'theme', theme.index);
  return result is List && result.length == 1 && result.single == theme.index;
}

Future<List<(int, int)>> readOriginalHits(
  MethodChannel channel,
  double x,
  double y, {
  void Function(int)? onImage,
}) async {
  if (!(x >= 0 && x <= 1 && y >= 0 && y <= 1)) return const [];
  final result = await _read(channel, 'hit', [
    (x * 100000).round(),
    (y * 100000).round(),
  ]);
  if (result case [num index]
      when index >= 0 && index < 4096 && index == index.truncate()) {
    onImage?.call(index.toInt());
    return const [];
  }
  if (result is! List || result.length > 2) return const [];
  final hits = <(int, int)>[];
  for (final pair in result) {
    if (pair case [num start, num end]
        when start >= 0 &&
            start < end &&
            end <= EpubOriginalPosition.maxLength &&
            start == start.truncate() &&
            end == end.truncate()) {
      hits.add((start.toInt(), end.toInt()));
    } else {
      return const [];
    }
  }
  return hits;
}

Future<bool> paintOriginalHighlights(
  MethodChannel channel,
  List<int> ranges,
) async {
  final result = await _read(channel, 'highlights', ranges);
  return result is List &&
      result.length == 1 &&
      result.single == ranges.length ~/ 3;
}

OriginalViewport? _viewport(Object? result) {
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

/// 固定页的视口只用于显示，不能当作原文位置。
Future<Size?> readFixedViewport(MethodChannel channel) async {
  final result = await _read(channel, 'fixedZoom', const <int>[]);
  if (result case [num width, num height]
      when width >= 1 && width <= 100000 && height >= 1 && height <= 100000) {
    return Size(width.toDouble(), height.toDouble());
  }
  return null;
}

Future<bool> fitOriginalPage(
  MethodChannel channel,
  Size page,
  Size viewport, {
  required bool fitWidth,
}) async {
  if (viewport.isEmpty || !viewport.isFinite) return false;
  final scale = pageFitScale(page, viewport, fitWidth: fitWidth);
  // 通道沿用整数白名单，六位小数精度足以覆盖大画布。
  final units = (scale * 1000000).round();
  if (units <= 0 || units > 0x7fffffff) return false;
  final result = await _read(channel, 'fixedZoom', [
    units,
    fixedReadingSize,
    fixedDoubleTapMin,
    fixedMagnificationMax,
    viewport.width.round(),
    viewport.height.round(),
  ]);
  return switch (result) {
    [1] => true,
    _ => false,
  };
}
