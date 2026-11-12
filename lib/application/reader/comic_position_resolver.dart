import 'package:fbooks/domain/reading/comic_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

/// 返回当前文档中的全局页码，无法唯一找回内容时返回 `null`。
int? resolveComicPosition(ComicDocument document, ComicPageLocator locator) {
  final fingerprint = locator.pageFingerprint;
  if (fingerprint != null) {
    if (locator.documentRevision != null &&
        locator.documentRevision == document.revision) {
      final original = document.pages
          .where(
            (page) =>
                (locator.chapterId == null
                    ? page.index == locator.pageIndex
                    : page.chapterId == locator.chapterId &&
                          page.chapterPageIndex == locator.pageIndex) &&
                page.fingerprint == fingerprint,
          )
          .toList();
      if (original.length == 1) return original.single.index;
    }
    final matches = document.pages
        .where((page) => page.fingerprint == fingerprint)
        .toList();
    return matches.length == 1 ? matches.single.index : null;
  }
  if (document.pages.isEmpty) return null;
  final mapped = document.pages
      .where(
        (page) =>
            locator.chapterId != null &&
            page.chapterId == locator.chapterId &&
            page.chapterPageIndex == locator.pageIndex,
      )
      .firstOrNull;
  if (mapped != null) return mapped.index;
  if (locator.chapterId != null &&
      document.chapterId != null &&
      locator.chapterId != document.chapterId) {
    return 0;
  }
  return locator.pageIndex.clamp(0, document.pages.length - 1);
}
