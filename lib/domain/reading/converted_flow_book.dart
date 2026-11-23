import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';

class ConvertedFlowBook {
  const ConvertedFlowBook({
    required this.document,
    required this.anchors,
    required this.footnotes,
    this.chapterKeyPrefixes = const {},
  });

  final FlowDocument document;
  final List<Map<String, List<int>>> anchors;
  final List<Map<String, FlowFootnote>> footnotes;
  final Map<String, String> chapterKeyPrefixes;
}

/// 逐章写出后、不保留正文树与资源的轻量索引。
///
/// [document] 的章节文本为空，字符数和 [canonicalTextDigests] 按原章节索引对应。
/// 章节正文、样式与资源由调用方另行保存。
class ConvertedFlowBookIndex {
  const ConvertedFlowBookIndex({
    required this.document,
    required this.canonicalTextDigests,
    required this.anchors,
    required this.footnotes,
    this.chapterKeyPrefixes = const {},
  });

  final FlowDocument document;
  final List<String> canonicalTextDigests;
  final List<Map<String, List<int>>> anchors;
  final List<Map<String, FlowFootnote>> footnotes;
  final Map<String, String> chapterKeyPrefixes;
}

class FlowConversionCancelled implements Exception {
  const FlowConversionCancelled();
}
