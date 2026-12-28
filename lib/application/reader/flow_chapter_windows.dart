import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';

/// 只在完整顶层块之间切分；容器、表格和列表内部保持原样。
List<FlowChapterWindow> partitionFlowChapter(
  FlowChapter chapter, {
  int targetCharacters = 32768,
}) {
  if (targetCharacters <= 0) throw ArgumentError.value(targetCharacters);
  final textIndex = FlowTextIndex(chapter);
  if (textIndex.text.length <= targetCharacters ||
      chapter.blocks.isEmpty ||
      chapter.inlines.isNotEmpty ||
      chapter.hasTransitionalHtml ||
      chapter.layoutFeatures.isNotEmpty ||
      flowBlocksText(chapter.blocks) != chapter.text) {
    return const [];
  }

  final groups = <List<FlowBlock>>[];
  final ends = <int>[];
  var current = <FlowBlock>[];
  var count = 0;
  var total = 0;
  for (final block in chapter.blocks) {
    final length = FlowTextIndex.normalize(block.text).length;
    // 复杂块不拆内部结构；零正文块附着相邻文字，不生成零长度窗口。
    // 字符窗口预算不等同于资源／节点预算，后者仍由正式编解码校验。
    if (length > targetCharacters) return const [];
    if (count > 0 && count + length > targetCharacters) {
      groups.add(current);
      ends.add(total);
      current = [];
      count = 0;
    }
    current.add(block);
    count += length;
    total += length;
  }
  if (count == 0 || total != textIndex.text.length || groups.isEmpty) {
    return const [];
  }
  groups.add(current);
  ends.add(total);
  final index = FlowChapterWindowIndex(
    chapterIndex: chapter.index,
    chapterKey: textIndex.chapterKey,
    revision: textIndex.revision,
    ends: ends,
  );
  final result = [
    for (final (i, blocks) in groups.indexed)
      FlowChapterWindow(
        index: index,
        window: i,
        content: FlowChapter(
          index: chapter.index,
          title: chapter.title,
          sourceKey: chapter.sourceKey,
          text: flowBlocksText(blocks),
          blocks: List.unmodifiable(blocks),
          embeddedFonts: chapter.embeddedFonts,
          hasMixedImages: chapter.hasMixedImages,
          requiresSpatialLayout: chapter.requiresSpatialLayout,
        ),
      ),
  ];
  // 精确比较原始正文，避免分组吞掉换行、空段或重复文字。
  if (result.map((w) => w.content.text).join('\n') != chapter.text) {
    return const [];
  }
  return List.unmodifiable(result);
}
