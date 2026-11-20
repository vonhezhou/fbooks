import 'package:fbooks/domain/reading/flow_document.dart';

/// 标题与唯一网格的无样式包装；作者外层盒保持独立，不据此吞掉边框或内外边距。
({List<FlowBlock> captions, FlowTable table})? flowTableCaptionGroup(
  FlowBlock block,
) {
  if (block.kind != FlowBlockKind.group ||
      block.boxKind != FlowBlockKind.table ||
      block.background != null ||
      block.padding != null ||
      block.margin != null ||
      block.decoration != null ||
      block.children.length < 2 ||
      block.children.last.kind != FlowBlockKind.table ||
      block.children
          .take(block.children.length - 1)
          .any((child) => child.kind != FlowBlockKind.paragraph)) {
    return null;
  }
  return (
    captions: block.children.sublist(0, block.children.length - 1),
    table: block.children.last.table!,
  );
}
