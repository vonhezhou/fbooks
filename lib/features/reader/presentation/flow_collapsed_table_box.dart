import 'package:fbooks/application/reader/flow_collapsed_table_layout.dart';
import 'package:fbooks/application/reader/flow_table_caption_group.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';

/// 仅处理 table 自身的包装盒；作者外围 div 等祖先样式照常保留。
FlowCollapsedTableLayout? collapsedFlowTableBox(
  FlowBlock block,
  TextReadingPreferences preferences,
) {
  if (block.kind != FlowBlockKind.group ||
      block.boxKind != FlowBlockKind.table) {
    return null;
  }
  final tables = block.children.expand((child) {
    if (child.table case final table?) return [table];
    final group = flowTableCaptionGroup(child);
    return group == null ? const <FlowTable>[] : [group.table];
  });
  if (tables.length != 1) return null;
  return buildFlowCollapsedTableLayout(
    tables.single,
    fontSize: preferences.fontSize,
    rootRightToLeft: preferences.rightToLeft,
  );
}
