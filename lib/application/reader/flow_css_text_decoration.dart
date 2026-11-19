import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_text_decoration_value.dart';
import 'package:fbooks/domain/reading/flow_text_decoration_line.dart';
import 'package:html/dom.dart' as dom;

const _atomicDisplays = {
  'inline-block',
  'inline-table',
  'inline-flex',
  'inline-grid',
};

Map<String, String> _expand(String property, String value) {
  if (property == 'display') {
    final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
    return const {
          'initial',
          'inherit',
          'unset',
          'contents',
          'inline-block',
          'inline-table',
          'inline',
          'block',
          'none',
          'table',
          'list-item',
          'table-row',
          'table-cell',
          'table-row-group',
          'table-header-group',
          'table-footer-group',
          'table-column',
          'table-column-group',
          'table-caption',
          'flex',
          'inline-flex',
          'grid',
          'inline-grid',
        }.contains(keyword)
        ? {property: keyword!}
        : const {};
  }
  return expandFlowCssTextDecorationDeclaration(property, value);
}

/// 装饰线经盒树向下延伸，子元素的 none 不能清除祖先线。
/// 只承载线类型；颜色／线型识别用于校验简写，其绘制仍待后续承载。
Map<dom.Element, Set<FlowTextDecorationLine>> resolveFlowCssTextDecorationLines(
  dom.Document document,
) {
  final styles = resolveFlowCss(
    document,
    properties: const {'text-decoration-line', 'display'},
    expandDeclaration: _expand,
    userAgentDeclarations: (element) => switch (element.localName) {
      'u' || 'ins' => const {'text-decoration-line': 'underline'},
      's' ||
      'del' ||
      'strike' => const {'text-decoration-line': 'line-through'},
      _ => const {},
    },
  );
  final own = <dom.Element, Set<FlowTextDecorationLine>>{};
  Set<FlowTextDecorationLine> ownLines(dom.Element element) =>
      own.putIfAbsent(element, () {
        final value = styles[element]?['text-decoration-line'];
        if (value == 'inherit' && element.parent != null) {
          return ownLines(element.parent!);
        }
        return Set.unmodifiable([
          for (final token in value?.split(' ') ?? const <String>[])
            ?switch (token) {
              'underline' => FlowTextDecorationLine.underline,
              'overline' => FlowTextDecorationLine.overline,
              'line-through' => FlowTextDecorationLine.lineThrough,
              _ => null,
            },
        ]);
      });
  final effective = <dom.Element, Set<FlowTextDecorationLine>>{};
  final displays = <dom.Element, String>{};
  // 这里只区分传播边界；普通 UA block／inline 都不会阻断祖先装饰线。
  String display(dom.Element element) => displays.putIfAbsent(element, () {
    final value = styles[element]?['display'];
    return switch (value) {
      'inherit' => element.parent == null ? 'inline' : display(element.parent!),
      'initial' || 'unset' || null => 'inline',
      _ => value,
    };
  });
  Set<FlowTextDecorationLine> compute(dom.Element element) =>
      effective.putIfAbsent(element, () {
        final box = display(element);
        return Set.unmodifiable({
          if (element.parent != null && !_atomicDisplays.contains(box))
            ...compute(element.parent!),
          if (box != 'contents') ...ownLines(element),
        });
      });
  return {
    for (final element in document.querySelectorAll('*'))
      element: compute(element),
  };
}
