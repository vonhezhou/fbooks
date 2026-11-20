import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';

// 输入解析器显式记录旧章节前缀与新包内键的来源关系，不猜测 OPF 目录或删除路径段。
// 应用层仍须比较完整规范正文并拒绝多对一；字面 # 造成多候选时不选择任意一方。
Map<String, String> epubFlowChapterAliases(
  FlowDocument legacy,
  ConvertedFlowBook target,
) {
  final aliases = <String, String>{};
  for (final chapter in legacy.chapters) {
    final key = chapter.sourceKey;
    if (key == null || !key.startsWith('epub:')) continue;
    if (key.length > 4096) continue;
    String? match;
    var position = -1;
    var count = 0;
    var ambiguous = false;
    while ((position = key.indexOf('#', position + 1)) >= 0) {
      if (++count > 64) {
        ambiguous = true;
        break;
      }
      final candidate =
          target.chapterKeyPrefixes[key.substring(0, position + 1)];
      if (candidate == null) continue;
      if (match != null) {
        ambiguous = true;
        break;
      }
      match = candidate;
    }
    if (!ambiguous && match != null && match != key) {
      aliases[key] = match;
    }
  }
  return Map.unmodifiable(aliases);
}
