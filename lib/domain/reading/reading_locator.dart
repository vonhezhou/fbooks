/// A format-aware, stable place in a publication.
///
/// UI page indices are intentionally not used as a universal position: comics,
/// EPUBs and plain text each need their own durable locator.
sealed class ReadingLocator {
  const ReadingLocator();
}

class ComicPageLocator extends ReadingLocator {
  const ComicPageLocator(
    this.pageIndex, {
    this.chapterId,
    this.documentRevision,
    this.pageFingerprint,
  }) : assert(pageIndex >= 0);

  final int pageIndex;
  final String? chapterId;
  final String? documentRevision;
  final String? pageFingerprint;
}

class EpubCfiLocator extends ReadingLocator {
  const EpubCfiLocator(this.cfi) : assert(cfi.length > 0);

  final String cfi;
}

class PdfPageLocator extends ReadingLocator {
  const PdfPageLocator(this.pageNumber, {this.textRanges = const []})
    : assert(pageNumber >= 1);

  final int pageNumber;
  final List<PdfTextRange> textRanges;
}

/// PDF 文本层的页内 UTF-16 半开范围，revision 标识该页完整文本。
class PdfTextRange {
  PdfTextRange({
    required this.pageNumber,
    required this.revision,
    required this.start,
    required this.end,
    this.version = 1,
  }) {
    if (pageNumber < 1 ||
        revision.isEmpty ||
        start < 0 ||
        end <= start ||
        version != 1) {
      throw ArgumentError("Invalid PDF text range");
    }
  }

  final int pageNumber;
  final String revision;
  final int start;
  final int end;
  final int version;
}

class AudioLocator extends ReadingLocator {
  const AudioLocator({
    required this.trackId,
    required this.revision,
    required this.position,
  });
  final String trackId;
  final String revision;
  final Duration position;
}

class TextOffsetLocator extends ReadingLocator {
  const TextOffsetLocator({
    required this.chapterIndex,
    required this.offset,
    this.paragraphIndex,
    this.characterOffset,
    this.chapterId,
    this.textRange,
  }) : assert(chapterIndex >= 0),
       assert(offset >= 0),
       assert((paragraphIndex == null) == (characterOffset == null)),
       assert(paragraphIndex == null || paragraphIndex >= 0),
       assert(characterOffset == null || characterOffset >= 0);

  final int chapterIndex;
  final int offset;
  final int? paragraphIndex;
  final int? characterOffset;
  final String? chapterId;
  final TextRange? textRange;
}

/// 一条批注按章节顺序持有的稳定文本范围。
///
/// 每章保留独立 key、revision 和规范坐标，旧单章定位不改写。
class TextMultiChapterLocator extends ReadingLocator {
  TextMultiChapterLocator(Iterable<TextOffsetLocator> ranges)
    : ranges = List.unmodifiable(ranges) {
    final keys = <String>{};
    var previous = -1;
    if (this.ranges.length < 2) {
      throw ArgumentError(
        'A multi-chapter locator requires at least two chapters',
      );
    }
    for (final locator in this.ranges) {
      final range = locator.textRange;
      if (locator.chapterIndex <= previous ||
          locator.offset < 0 ||
          (locator.paragraphIndex == null) !=
              (locator.characterOffset == null) ||
          (locator.paragraphIndex != null && locator.paragraphIndex! < 0) ||
          (locator.characterOffset != null && locator.characterOffset! < 0) ||
          range == null ||
          range.version != 1 ||
          range.start >= range.end ||
          (locator.chapterId != null &&
              locator.chapterId != range.chapterKey) ||
          !keys.add(range.chapterKey)) {
        throw ArgumentError(
          'Multi-chapter ranges require ordered unique stable chapters',
        );
      }
      previous = locator.chapterIndex;
    }
  }

  final List<TextOffsetLocator> ranges;
}

/// 文本定位中可分别验证、展示及跳转的章节部分。
extension TextLocatorSegments on ReadingLocator {
  Iterable<TextOffsetLocator> get textSegments => switch (this) {
    TextOffsetLocator locator => [locator],
    TextMultiChapterLocator(:final ranges) => ranges,
    _ => const [],
  };
}

/// 章节规范文本中的半开区间，空区间表示阅读光标。
///
/// version 1 忽略空白和对象占位符，以 UTF-16 单元计数。
/// revision 只用于检测内容变化，不用于安全校验。
class TextRange {
  TextRange({
    required this.chapterKey,
    required this.revision,
    required this.start,
    required this.end,
    this.version = 1,
  }) {
    if (chapterKey.isEmpty ||
        revision.isEmpty ||
        version < 1 ||
        start < 0 ||
        end < start) {
      throw ArgumentError('Invalid text range');
    }
  }

  final String chapterKey;
  final String revision;
  final int start;
  final int end;
  final int version;
}
