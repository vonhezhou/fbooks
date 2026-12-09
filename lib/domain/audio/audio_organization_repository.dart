/// 整理只改变书籍归属与顺序，保持音轨身份、文件和播放时钟。
abstract interface class AudioOrganizationRepository {
  Future<void> reorder(String publicationId, List<String> orderedTrackIds);
  Future<void> move({
    required String sourceId,
    required String targetId,
    required List<String> trackIds,
  });
}

class AudioOrganizationConflict implements Exception {
  const AudioOrganizationConflict();
}
