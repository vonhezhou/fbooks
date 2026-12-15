import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/data/reader/markup_document.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:image/image.dart' as image;
import 'package:xml/xml.dart';

class PreparedSvgImage {
  const PreparedSvgImage(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final double width;
  final double height;
}

Future<PreparedSvgImage> readLocalSvgImage(Uri location) =>
    Isolate.run(() async {
      final file = File.fromUri(location);
      if (await file.length() > 4 * 1024 * 1024) {
        throw const FormatException('SVG exceeds 4 MiB');
      }
      return LocalSvgImage(await file.readAsBytes()).prepare();
    });

bool looksLikeSvg(Uint8List bytes) {
  final prefix = utf8
      .decode(bytes.take(4096).toList(), allowMalformed: true)
      .trimLeft();
  return prefix.startsWith('<') &&
      RegExp(r'<(?:[\w.-]+:)?svg(?:\s|>)').hasMatch(prefix);
}

/// 只允许包内提供的栅格资源和文档内片段，呈现器收到的 SVG 不再需要外部 I/O。
class LocalSvgImage {
  LocalSvgImage(Uint8List bytes) {
    if (bytes.length > 4 * 1024 * 1024) {
      throw const FormatException('SVG exceeds 4 MiB');
    }
    try {
      document = XmlDocument.parse(decodeMarkupText(bytes));
    } on XmlException {
      throw const FormatException('Invalid SVG document');
    }
    if (document.rootElement.name.local != 'svg') {
      throw const FormatException('A standalone SVG document is required');
    }
    var count = 0;
    void validate(XmlElement element, int depth) {
      if (++count > 10000 || depth > 128) {
        throw const FormatException('SVG structure exceeds supported limits');
      }
      if (depth > 0 && element.name.local == 'svg') {
        throw const FormatException('Nested SVG viewports are unsupported');
      }
      if (!const {
        'svg',
        'g',
        'a',
        'use',
        'symbol',
        'mask',
        'pattern',
        'radialGradient',
        'linearGradient',
        'clipPath',
        'image',
        'text',
        'tspan',
        'circle',
        'path',
        'rect',
        'polygon',
        'polyline',
        'ellipse',
        'line',
        'defs',
        'stop',
        'style',
        'title',
        'desc',
      }.contains(element.name.local)) {
        throw FormatException('Unsupported SVG element ${element.name.local}');
      }
      for (final child in element.childElements.toList()) {
        if (child.name.local == 'script' || child.name.local == 'metadata') {
          child.parent!.children.remove(child);
        } else {
          validate(child, depth + 1);
        }
      }
    }

    validate(document.rootElement, 0);
  }

  late final XmlDocument document;

  Iterable<String> get rasterReferences sync* {
    for (final element in document.descendants.whereType<XmlElement>()) {
      if (element.name.local != 'image') continue;
      for (final attribute in element.attributes.where(
        (a) => a.name.local == 'href',
      )) {
        final uri = Uri.tryParse(attribute.value);
        if (uri != null &&
            !uri.hasScheme &&
            !uri.hasAuthority &&
            uri.path.isNotEmpty) {
          yield attribute.value;
        }
      }
    }
  }

  PreparedSvgImage prepare({Uint8List? Function(String)? resolveRaster}) {
    final root = document.rootElement;
    for (final element in root.descendants.whereType<XmlElement>().followedBy([
      root,
    ])) {
      element.attributes.removeWhere(
        (attribute) =>
            attribute.name.local.toLowerCase().startsWith('on') ||
            element.name.local == 'a' && attribute.name.local == 'href',
      );
      for (final attribute in element.attributes) {
        if (attribute.name.local == 'href') {
          final value = attribute.value.trim();
          if (value.startsWith('#') && element.name.local != 'image') continue;
          final uri = Uri.tryParse(value);
          if (element.name.local == 'image') {
            final Uint8List? bytes;
            if (uri?.scheme == 'data') {
              bytes = uri!.data?.contentAsBytes();
            } else if (uri != null && !uri.hasScheme && !uri.hasAuthority) {
              bytes = resolveRaster?.call(value);
            } else {
              bytes = null;
            }
            final decoder = bytes == null
                ? null
                : image.findDecoderForData(bytes);
            final mime = switch (decoder?.format) {
              image.ImageFormat.png => 'image/png',
              image.ImageFormat.jpg => 'image/jpeg',
              image.ImageFormat.gif => 'image/gif',
              image.ImageFormat.webp => 'image/webp',
              image.ImageFormat.bmp => 'image/bmp',
              _ => null,
            };
            if (mime == null) {
              throw const FormatException('SVG raster resource is unavailable');
            }
            attribute.value = 'data:$mime;base64,${base64Encode(bytes!)}';
          } else {
            throw const FormatException(
              'External SVG references are unsupported',
            );
          }
        } else {
          _validateCssReference(attribute.value);
        }
      }
      if (element.name.local == 'style') {
        _validateCssReference(element.innerText);
      }
    }
    final viewBox = root
        .getAttribute('viewBox')
        ?.trim()
        .split(RegExp(r'[\s,]+'))
        .map(double.tryParse)
        .toList();
    double? dimension(String name) {
      final value = root.getAttribute(name)?.trim();
      if (value == null) return null;
      final token = consumeFlowCssNumberToken(value, 0);
      if (token == null) return null;
      final number = double.tryParse(token.text);
      if (number == null || number <= 0) return null;
      if (!number.isFinite) throw const FormatException('Invalid SVG size');
      if (token.end == value.length) return number;
      // 相对单位缺少外部布局上下文，继续按 viewBox 推导。
      final unit = value.substring(token.end);
      final length = flowCssLengthForUnit(number, unit);
      return length?.unit == FlowLengthUnit.pixels ? length!.value : null;
    }

    final hasViewBox =
        viewBox?.length == 4 &&
        viewBox!.every((v) => v != null && v.isFinite) &&
        viewBox[2]! > 0 &&
        viewBox[3]! > 0;
    if (viewBox != null && !hasViewBox) {
      throw const FormatException('Invalid SVG viewBox');
    }
    final ratio = hasViewBox ? viewBox[2]! / viewBox[3]! : 2.0;
    var width = dimension('width');
    var height = dimension('height');
    width ??= height == null
        ? (hasViewBox ? viewBox[2]! : 300)
        : height * ratio;
    height ??= width / ratio;
    if (!width.isFinite ||
        !height.isFinite ||
        width > 100000 ||
        height > 100000) {
      throw const FormatException('Invalid SVG viewport');
    }
    root.setAttribute('width', '$width');
    root.setAttribute('height', '$height');
    root.setAttribute('xmlns', 'http://www.w3.org/2000/svg');
    root.setAttribute('xmlns:xlink', 'http://www.w3.org/1999/xlink');
    final bytes = Uint8List.fromList(utf8.encode(root.toXmlString()));
    if (bytes.length > 4 * 1024 * 1024) {
      throw const FormatException('Prepared SVG exceeds 4 MiB');
    }
    return PreparedSvgImage(bytes, width, height);
  }
}

void _validateCssReference(String value) {
  if (RegExp(r'@import|@font-face', caseSensitive: false).hasMatch(value)) {
    throw const FormatException('External SVG styles are unsupported');
  }
  for (final match in RegExp(
    r'''url\(\s*["']?([^\)"']*)["']?\s*\)''',
    caseSensitive: false,
  ).allMatches(value)) {
    if (!match.group(1)!.trim().startsWith('#')) {
      throw const FormatException('External SVG styles are unsupported');
    }
  }
}
