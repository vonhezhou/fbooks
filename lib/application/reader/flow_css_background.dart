import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_color.dart';
import 'package:html/dom.dart' as dom;
import 'package:fbooks/domain/reading/flow_background_image.dart';

/// 单层包内栅格背景。比例位置以 0..1 表示，不含框架绘制类型。
class FlowCssBackground {
  const FlowCssBackground({
    required this.bytes,
    required this.size,
    required this.repeat,
    required this.x,
    required this.y,
  });

  final Uint8List bytes;
  final String size;
  final String repeat;
  final double x;
  final double y;

  FlowBackgroundImage toFlowBackground() => FlowBackgroundImage(
    bytes: bytes,
    x: x,
    y: y,
    fit: switch (size) {
      'cover' => FlowBackgroundFit.cover,
      'contain' => FlowBackgroundFit.contain,
      _ => FlowBackgroundFit.natural,
    },
    repeat: switch (repeat) {
      'repeat' => FlowBackgroundRepeat.both,
      'repeat-x' => FlowBackgroundRepeat.horizontal,
      'repeat-y' => FlowBackgroundRepeat.vertical,
      _ => FlowBackgroundRepeat.none,
    },
  );
}

const _properties = {
  'background-image',
  'background-size',
  'background-repeat',
  'background-position',
  'background-attachment',
  'background-origin',
  'background-clip',
};
final _url = RegExp(r'''url\(\s*(?:"([^"]*)"|'([^']*)'|([^)]*))\s*\)''');

Map<dom.Element, FlowCssBackground> resolveFlowCssBackgrounds(
  dom.Document document, {
  Uint8List? Function(String reference)? resolveImage,
}) {
  final styles = resolveFlowCss(
    document,
    properties: _properties,
    expandDeclaration: _expand,
  );
  // 同一张背景在多个段落使用时共用解码输入，不复制大段 data URI 或字节。
  final images = <String, Uint8List?>{};
  final result = <dom.Element, FlowCssBackground>{};
  for (final entry in styles.entries) {
    final values = entry.value;
    final image = values['background-image'];
    if (image == null) continue;
    final match = _url.firstMatch(image);
    if (match == null || match.start != 0 || match.end != image.length) {
      continue;
    }
    final uri = (match[1] ?? match[2] ?? match[3]!).trim();
    final size = (values['background-size'] ?? 'auto').toLowerCase();
    final repeat = (values['background-repeat'] ?? 'repeat').toLowerCase();
    final position = _position(values['background-position'] ?? '0% 0%');
    if (!{'auto', 'auto auto', 'cover', 'contain'}.contains(size) ||
        !{'repeat', 'repeat-x', 'repeat-y', 'no-repeat'}.contains(repeat) ||
        position == null ||
        !{'scroll', null}.contains(values['background-attachment']) ||
        !{'padding-box', null}.contains(values['background-origin']) ||
        !{
          'border-box',
          'padding-box',
          null,
        }.contains(values['background-clip'])) {
      continue;
    }
    final bytes = images.putIfAbsent(
      uri,
      () => resolveFlowCssRaster(uri, resolveLocal: resolveImage),
    );
    if (bytes == null) continue;
    result[entry.key] = FlowCssBackground(
      bytes: bytes,
      size: size,
      repeat: repeat,
      x: position.$1,
      y: position.$2,
    );
  }
  return result;
}

Map<String, String> _expand(String property, String value) {
  if (property != 'background') return {property: value};
  // 简写必须重置所有长写，包含 none 与暂不支持的语法，避免旧图片意外残留。
  final result = {
    'background-image': 'none',
    'background-size': 'auto',
    'background-repeat': 'repeat',
    'background-position': '0% 0%',
    'background-attachment': 'scroll',
    'background-origin': 'padding-box',
    'background-clip': 'border-box',
  };
  final matches = _url.allMatches(value).toList();
  if (matches.length != 1) return result;
  final match = matches.single;
  final remainder = value.replaceRange(match.start, match.end, '').trim();
  final parts = splitFlowCssComponents(remainder);
  if (parts == null) return result;
  final position = <String>[];
  String? size;
  String repeat = 'repeat';
  var afterSlash = false;
  var color = false;
  for (final part in parts) {
    final token = part.toLowerCase();
    if (token == '/') {
      if (afterSlash) return result;
      afterSlash = true;
    } else if (parseFlowCssColor(token) != null) {
      if (color) return result;
      color = true;
    } else if ({
      'repeat',
      'repeat-x',
      'repeat-y',
      'no-repeat',
    }.contains(token)) {
      repeat = token;
    } else if (afterSlash && {'auto', 'cover', 'contain'}.contains(token)) {
      if (size != null) return result;
      size = token;
    } else if (!afterSlash) {
      position.add(token);
    } else {
      return result;
    }
  }
  if (position.isNotEmpty && _position(position.join(' ')) == null) {
    return result;
  }
  return {
    ...result,
    'background-image': match[0]!,
    'background-repeat': repeat,
    'background-position': position.isEmpty ? '0% 0%' : position.join(' '),
    'background-size': size ?? 'auto',
  };
}

(double, double)? _position(String value) {
  var parts = value.toLowerCase().split(RegExp(r'\s+'));
  if (parts.length == 1) {
    parts = {'top', 'bottom'}.contains(parts.single)
        ? ['center', parts.single]
        : [parts.single, 'center'];
  }
  if (parts.length != 2) return null;
  if ({'top', 'bottom'}.contains(parts[0]) ||
      {'left', 'right'}.contains(parts[1])) {
    parts = parts.reversed.toList();
  }
  double? component(String value, String start, String end) {
    if (value == start) return 0;
    if (value == 'center') return .5;
    if (value == end) return 1;
    if (!value.endsWith('%')) return value == '0' ? 0 : null;
    final number = double.tryParse(value.substring(0, value.length - 1));
    return number != null && number.isFinite ? number / 100 : null;
  }

  final x = component(parts[0], 'left', 'right');
  final y = component(parts[1], 'top', 'bottom');
  return x == null || y == null ? null : (x, y);
}
