import 'dart:math' as math;

import 'package:fbooks/domain/reading/flow_box_decoration.dart';

/// 解析共享级联器输出的色值；命名色已由 csslib 展开为十六进制。
FlowBoxColor? parseFlowCssColor(String source) {
  final value = source.trim().toLowerCase();
  if (value == 'transparent') return const FlowBoxColor(0);
  if (value == 'currentcolor') return const FlowBoxColor.current();
  // csslib 的 SVG 命名色表早于 CSS Color 4。
  if (value == 'rebeccapurple') return const FlowBoxColor(0xff663399);
  final hex = RegExp(r'^#([0-9a-f]{3}|[0-9a-f]{4}|[0-9a-f]{6}|[0-9a-f]{8})$')
      .firstMatch(value)?[1];
  if (hex != null) {
    final expanded = hex.length <= 4
        ? hex.split('').map((v) => '$v$v').join()
        : hex;
    final rgb = int.parse(expanded.substring(0, 6), radix: 16);
    final alpha = expanded.length == 8
        ? int.parse(expanded.substring(6), radix: 16)
        : 255;
    return FlowBoxColor((alpha << 24) | rgb);
  }
  final function = RegExp(r'^(rgb|rgba|hsl|hsla)\((.*)\)$').firstMatch(value);
  if (function == null) return null;
  final arguments = function[2]!.trim();
  final comma = arguments.contains(',');
  if (comma && arguments.contains('/')) return null;
  late final List<String> parts;
  if (comma) {
    parts = arguments.split(',').map((p) => p.trim()).toList();
  } else {
    final sections = arguments.split('/');
    if (sections.length > 2) return null;
    parts = sections.first.trim().split(RegExp(r'\s+'));
    if (parts.length != 3) return null;
    if (sections.length == 2) parts.add(sections.last.trim());
  }
  if (parts.length != 3 && parts.length != 4) return null;
  double? number(String text) {
    final result = double.tryParse(text);
    return result != null && result.isFinite ? result : null;
  }

  double? fraction(String text) {
    final percent = text.endsWith('%');
    final result = number(percent ? text.substring(0, text.length - 1) : text);
    return result == null
        ? null
        : (result / (percent ? 100 : 1)).clamp(0.0, 1.0).toDouble();
  }

  final alpha = parts.length == 4 ? fraction(parts[3]) : 1.0;
  if (alpha == null) return null;
  List<double> channels;
  if (function[1]!.startsWith('rgb')) {
    final parsed = parts.take(3).map((part) {
      final percent = part.endsWith('%');
      final result = number(
        percent ? part.substring(0, part.length - 1) : part,
      );
      return result == null
          ? null
          : (result / (percent ? 100 : 255)).clamp(0.0, 1.0).toDouble();
    }).toList();
    if (parsed.any((v) => v == null)) return null;
    channels = parsed.cast<double>();
  } else {
    final hue = RegExp(r'^([+-]?(?:\d+(?:\.\d*)?|\.\d+))(deg|grad|rad|turn)?$')
        .firstMatch(parts[0]);
    if (hue == null || !parts[1].endsWith('%') || !parts[2].endsWith('%')) {
      return null;
    }
    var h = number(hue[1]!);
    final saturation = fraction(parts[1]);
    final lightness = fraction(parts[2]);
    if (h == null || saturation == null || lightness == null) return null;
    h *= switch (hue[2]) {
      'grad' => .9,
      'rad' => 180 / math.pi,
      'turn' => 360,
      _ => 1,
    };
    if (!h.isFinite) return null;
    final segment = (h % 360) / 60;
    final chroma = (1 - (2 * lightness - 1).abs()) * saturation;
    final x = chroma * (1 - (segment % 2 - 1).abs());
    final offset = lightness - chroma / 2;
    channels = switch (segment.floor()) {
      0 => [chroma, x, 0.0],
      1 => [x, chroma, 0.0],
      2 => [0.0, chroma, x],
      3 => [0.0, x, chroma],
      4 => [x, 0.0, chroma],
      _ => [chroma, 0.0, x],
    };
    channels = channels.map((v) => v + offset).toList();
  }
  return FlowBoxColor(
    ((alpha * 255).round() << 24) |
        ((channels[0] * 255).round() << 16) |
        ((channels[1] * 255).round() << 8) |
        (channels[2] * 255).round(),
  );
}

/// 按空白切分 CSS 分量，保留括号内的函数及其空格，不接受未闭合函数。
List<String>? splitFlowCssComponents(String value) {
  final parts = <String>[];
  var start = 0;
  var depth = 0;
  String? quote;
  for (var i = 0; i < value.length; i++) {
    final character = value[i];
    if (quote != null) {
      if (character == r'\') {
        i++;
      } else if (character == quote) {
        quote = null;
      } else if (const {'\n', '\r', '\f'}.contains(character)) {
        return null;
      }
      continue;
    }
    if (character == '"' || character == "'") {
      quote = character;
      continue;
    }
    if (character == '(') depth++;
    if (character == ')' && --depth < 0) return null;
    if (depth == 0 && character == '/') {
      if (i > start) parts.add(value.substring(start, i));
      parts.add('/');
      start = i + 1;
    }
    if (depth == 0 && character.trim().isEmpty) {
      if (i > start) parts.add(value.substring(start, i));
      start = i + 1;
    }
  }
  if (depth != 0 || quote != null) return null;
  if (start < value.length) parts.add(value.substring(start));
  return parts;
}
