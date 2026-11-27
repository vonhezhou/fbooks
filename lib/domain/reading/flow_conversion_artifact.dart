import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/publication/publication.dart';

class FlowConversionKey {
  const FlowConversionKey({
    required this.publicationId,
    required this.assetId,
    required this.sourceDigest,
    required this.converterVersion,
    required this.profileVersion,
    required this.documentVersion,
  });

  final String publicationId;
  final String assetId;
  final String sourceDigest;
  final String converterVersion;
  final int profileVersion;
  final int documentVersion;
}

class FlowConversionArtifact {
  const FlowConversionArtifact({
    required this.key,
    required this.book,
    this.notices = const {},
    this.unavailableResources = const {},
  });

  final FlowConversionKey key;
  final ConvertedFlowBook book;
  final Map<String, List<String>> notices;
  final Set<String> unavailableResources;
}

abstract interface class FlowConversionArtifactRepository {
  Future<FlowConversionArtifact?> load(FlowConversionKey key);
  Future<void> publish(
    FlowConversionArtifact artifact, {
    bool Function()? isCancelled,
  });
}

abstract interface class FlowPublicationConverter {
  Future<FlowConversionArtifact> convert(
    Publication publication, {
    bool Function()? isCancelled,
  });
}

/// 分章转换完成后可发布的索引与转换说明。
class FlowChapterConversionResult {
  const FlowChapterConversionResult({
    required this.index,
    this.notices = const {},
    this.unavailableResources = const {},
  });

  final ConvertedFlowBookIndex index;
  final Map<String, List<String>> notices;
  final Set<String> unavailableResources;
}

/// 固定快照的章节访问，关闭前持续保护尚未读取的文件。
abstract interface class FlowChapterReader {
  Future<FlowChapter> loadChapter(int index);
  Future<void> close();
}

class FlowChapterConversionArtifact {
  const FlowChapterConversionArtifact({
    required this.key,
    required this.result,
    required this.reader,
  });
  final FlowConversionKey key;
  final FlowChapterConversionResult result;
  final FlowChapterReader reader;
}

abstract interface class FlowChapterArtifactRepository {
  Future<FlowChapterConversionArtifact?> openChapters(FlowConversionKey key);
  Future<void> publishChapters(
    FlowConversionKey key, {
    required Future<FlowChapterConversionResult> Function(
      Future<void> Function(FlowChapter) writeChapter,
    )
    produce,
    Future<void> Function()? beforePublish,
    bool Function()? isCancelled,
  });
}

abstract interface class FlowChapterPublicationConverter {
  /// [sourceDigestHint] 仅用于产物查询；实现仍须复核原件及转换输入。
  Future<FlowChapterConversionArtifact> convertChapters(
    Publication publication, {
    bool Function()? isCancelled,
    String? sourceDigestHint,
  });
}
