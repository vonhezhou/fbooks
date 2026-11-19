import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_background_geometry.dart';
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
  ...flowCssBackgroundGeometryProperties,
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
  final computed = <dom.Element, Map<String, String>>{};
  String computedValue(dom.Element element, String property) {
    final path = <dom.Element>[];
    dom.Element? cursor = element;
    var value = flowCssBackgroundInitialValues[property]!;
    while (cursor != null) {
      if (computed[cursor]?[property] case final cached?) {
        value = cached;
        break;
      }
      path.add(cursor);
      final declaration = styles[cursor]?[property];
      final keyword = declaration?.trim().toLowerCase();
      if (keyword == 'inherit') {
        cursor = cursor.parent;
      } else {
        if (declaration != null && keyword != 'initial' && keyword != 'unset') {
          value = declaration;
        }
        break;
      }
    }
    for (final ancestor in path) {
      (computed[ancestor] ??= {})[property] = value;
    }
    return value;
  }

  final result = <dom.Element, FlowCssBackground>{};
  for (final entry in styles.entries) {
    final values = {
      for (final property in _properties)
        property: computedValue(entry.key, property),
    };
    final image = values['background-image'];
    if (image == null) continue;
    final match = _url.firstMatch(image);
    if (match == null || match.start != 0 || match.end != image.length) {
      continue;
    }
    final uri = (match[1] ?? match[2] ?? match[3]!).trim();
    final size = (values['background-size'] ?? 'auto').toLowerCase();
    final repeat = (values['background-repeat'] ?? 'repeat').toLowerCase();
    final position = parseFlowCssBackgroundPosition(
      values['background-position'] ?? '0% 0%',
    );
    if (flowCssBackgroundGeometryProperties.any(
          (property) =>
              values[property] != null &&
              !flowCssBackgroundGeometrySupport(property, values[property]!),
        ) ||
        position == null) {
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
  final keyword = value.trim().toLowerCase();
  if (flowCssBackgroundGlobalKeywords.contains(keyword)) {
    return keyword == 'inherit'
        ? {for (final property in _properties) property: 'inherit'}
        : flowCssBackgroundInitialValues;
  }
  // 简写必须重置所有长写，包含 none 与暂不支持的语法，避免旧图片意外残留。
  final result = flowCssBackgroundInitialValues;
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
  if (position.isNotEmpty &&
      parseFlowCssBackgroundPosition(position.join(' ')) == null) {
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
