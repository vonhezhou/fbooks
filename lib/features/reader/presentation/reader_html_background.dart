import 'package:fbooks/application/reader/flow_css_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:html/dom.dart' as dom;

/// 在既有 CSS 盒内绘制背景，不增加可选文字、图像语义或分页区间。
class ReaderHtmlBackgroundExtension extends HtmlExtension {
  dom.Element? _root;
  Map<dom.Element, FlowCssBackground> _backgrounds = const {};
  final _building = <dom.Element>{};

  @override
  Set<String> get supportedTags => const {};

  @override
  bool matches(ExtensionContext context) {
    if (context.currentStep != CurrentStep.building ||
        context.element == null ||
        _building.contains(context.element) ||
        !(context.style?.display?.isBlock == true ||
            context.style?.display == Display.listItem)) {
      return false;
    }
    final root = context.parser.htmlData;
    if (!identical(_root, root)) {
      _root = root;
      final document = root.parentNode;
      _backgrounds = document is dom.Document
          ? resolveFlowCssBackgrounds(document)
          : const {};
    }
    return _backgrounds.containsKey(context.element);
  }

  @override
  InlineSpan build(ExtensionContext context) {
    late final InlineSpan span;
    _building.add(context.element!);
    try {
      // 其他扩展也可能委托原始构建；同一元素在这条链上只绘制一次背景。
      span = context.parser.buildFromExtension(
        context,
        extensionsToIgnore: {this},
      );
    } finally {
      _building.remove(context.element);
    }
    if (span is! WidgetSpan) return span;
    final background = _backgrounds[context.element]!;
    Widget decorate(Widget widget) {
      if (widget is Directionality) {
        return Directionality(
          textDirection: widget.textDirection,
          child: decorate(widget.child),
        );
      }
      if (widget is! CssBoxWidget) return widget;
      return CssBoxWidget(
        key: widget.key,
        style: widget.style,
        textDirection: widget.textDirection,
        childIsReplaced: widget.childIsReplaced,
        shrinkWrap: widget.shrinkWrap,
        top: widget.top,
        child: Builder(
          builder: (context) {
            final direction =
                widget.textDirection ?? Directionality.of(context);
            final padding =
                widget.style.padding?.resolve(direction) ?? EdgeInsets.zero;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: -padding.top,
                  left: -padding.left,
                  right: -padding.right,
                  bottom: -padding.bottom,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          image: DecorationImage(
                            image: MemoryImage(background.bytes),
                            fit: switch (background.size) {
                              'cover' => BoxFit.cover,
                              'contain' => BoxFit.contain,
                              _ => BoxFit.none,
                            },
                            repeat: switch (background.repeat) {
                              'repeat' => ImageRepeat.repeat,
                              'repeat-x' => ImageRepeat.repeatX,
                              'repeat-y' => ImageRepeat.repeatY,
                              _ => ImageRepeat.noRepeat,
                            },
                            alignment: Alignment(
                              background.x * 2 - 1,
                              background.y * 2 - 1,
                            ),
                            // 暗色阅读优先保证浅色正文在出版物背景上的对比度。
                            colorFilter:
                                Theme.of(context).brightness == Brightness.dark
                                ? const ColorFilter.mode(
                                    Color(0xff505050),
                                    BlendMode.modulate,
                                  )
                                : null,
                            // 装饰损坏时保留背景色与正文，不改变布局。
                            onError: (_, _) {},
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                widget.child,
              ],
            );
          },
        ),
      );
    }

    return WidgetSpan(
      alignment: span.alignment,
      baseline: span.baseline,
      child: decorate(span.child),
    );
  }
}
