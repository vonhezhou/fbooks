import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';

/// 列表装饰只读取章节已解析的包内图片，不参与正文坐标和选文。
class ReaderHtmlListImageExtension extends HtmlExtension {
  const ReaderHtmlListImageExtension();

  @override
  Set<String> get supportedTags => const {};

  @override
  bool matches(ExtensionContext context) =>
      context.currentStep == CurrentStep.building &&
      context.style?.listStyleImage != null &&
      (context.style?.display == Display.listItem ||
          const {'ol', 'ul'}.contains(context.elementName));

  @override
  InlineSpan build(ExtensionContext context) {
    final source = context.style!;
    if (source.display != Display.listItem) {
      final span = context.parser.buildFromExtension(
        context,
        extensionsToIgnore: {this},
      );
      if (span is! WidgetSpan || source.direction == null) return span;
      // CSS 盒子的逻辑缩进也需要实际 Directionality，否则 RTL 标记会被裁掉。
      return WidgetSpan(
        alignment: span.alignment,
        baseline: span.baseline,
        child: Directionality(
          textDirection: source.direction!,
          child: span.child,
        ),
      );
    }
    // copyWith 的 null 表示保留，必须显式清除以阻止库内 Image.network。
    final style = source.copyWith()..listStyleImage = null;
    final children = context.inlineSpanChildren!;
    final bytes = _imageBytes(source.listStyleImage!.uriText);
    final key = AnchorKey.of(context.parser.key, context.styledElement);
    final Widget child;
    if (bytes == null) {
      child = CssBoxWidget.withInlineSpanChildren(
        key: key,
        style: style,
        shrinkWrap: context.parser.shrinkWrap,
        children: List.of(children),
      );
    } else {
      final em = source.fontSize?.value ?? 16;
      final marker = _ListImageMarker(
        bytes: bytes,
        size: em,
        fallback: source.marker,
      );
      style.marker = Marker(content: Content.none);
      final inside = source.listStylePosition == ListStylePosition.inside;
      final text = Text.rich(
        TextSpan(
          style: style.generateTextStyle(),
          children: [
            if (inside)
              WidgetSpan(
                alignment: ui.PlaceholderAlignment.middle,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(end: em * .25),
                  child: marker,
                ),
              ),
            ...children,
          ],
        ),
        textAlign: style.textAlign ?? TextAlign.start,
        textDirection: style.direction,
        maxLines: style.maxLines,
        overflow: style.textOverflow ?? TextOverflow.clip,
      );
      child = CssBoxWidget(
        key: key,
        style: style,
        shrinkWrap: context.parser.shrinkWrap,
        child: inside
            ? text
            : Directionality(
                textDirection:
                    style.direction ?? Directionality.of(context.buildContext!),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    text,
                    PositionedDirectional(
                      start: -em * 1.25,
                      top: em * ((style.lineHeight?.size ?? 1) - 1) / 2,
                      child: marker,
                    ),
                  ],
                ),
              ),
      );
    }
    return WidgetSpan(
      alignment: source.verticalAlign.toPlaceholderAlignment(Display.listItem),
      baseline: TextBaseline.alphabetic,
      child: child,
    );
  }
}

Uint8List? _imageBytes(String value) {
  try {
    final data = Uri.tryParse(value)?.data;
    if (data == null ||
        !const {
          'image/png',
          'image/jpeg',
          'image/gif',
          'image/webp',
          'image/bmp',
        }.contains(data.mimeType.toLowerCase())) {
      return null;
    }
    final bytes = data.contentAsBytes();
    return bytes.isEmpty ? null : bytes;
  } on FormatException {
    return null;
  }
}

class _ListImageMarker extends StatelessWidget {
  const _ListImageMarker({
    required this.bytes,
    required this.size,
    required this.fallback,
  });

  final Uint8List bytes;
  final double size;
  final Marker? fallback;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    excludeSemantics: true,
    child: SelectionContainer.disabled(
      // 解码失败也保持相同装饰尺寸，避免异步重排移动正文锚点。
      child: SizedBox.square(
        dimension: size,
        child: Image.memory(
          bytes,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => Center(
            child: Text(
              fallback?.content.replacementContent ?? '',
              style: fallback?.style?.generateTextStyle(),
              maxLines: 1,
            ),
          ),
        ),
      ),
    ),
  );
}
