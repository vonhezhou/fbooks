import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

/// 使用当前会话已验证的固定输入，只读取原范围覆盖的正文窗口。
class FlowAnnotationEvidenceReader implements AnnotationEvidenceReader {
  FlowAnnotationEvidenceReader(this.session);
  final FlowReadingSession session;
  final _chapters = <int, Future<FlowChapter>>{};
  final _windows = <(int, int), Future<FlowChapterWindow>>{};
  @override
  String get publicationId => session.document.publicationId;

  @override
  Future<AnnotationSourceIdentity?> sourceIdentity() async {
    final source = session;
    return source is FlowAnnotationEvidenceReadingSession
        ? (source as FlowAnnotationEvidenceReadingSession)
              .annotationSourceIdentity
        : null;
  }

  @override
  Future<String?> readQuote(ReadingLocator locator) async {
    if (locator is! TextOffsetLocator) return null;
    final range = locator.textRange;
    final chapters = session.document.chapters;
    if (range == null ||
        range.version != 1 ||
        range.start >= range.end ||
        (locator.chapterId != null && locator.chapterId != range.chapterKey) ||
        locator.chapterIndex < 0 ||
        locator.chapterIndex >= chapters.length) {
      return null;
    }
    final chapter = chapters[locator.chapterIndex];
    if (chapter.index != locator.chapterIndex ||
        (chapter.sourceKey ?? 'chapter:${chapter.index}') != range.chapterKey ||
        chapters
                .where(
                  (entry) =>
                      (entry.sourceKey ?? 'chapter:${entry.index}') ==
                      range.chapterKey,
                )
                .length !=
            1) {
      return null;
    }
    final windows = session is FlowChapterWindowReader
        ? session as FlowChapterWindowReader
        : null;
    final directory = windows?.chapterWindows(locator.chapterIndex);
    if (directory == null) {
      final loaded = await _chapter(locator.chapterIndex);
      return _strictQuote(FlowTextIndex(loaded), range);
    }
    if (directory.chapterKey != range.chapterKey ||
        directory.revision != range.revision ||
        range.end > directory.characterCount) {
      return null;
    }
    final first = directory.windowAt(range.start);
    final last = directory.windowAt(range.end - 1);
    final pieces = <String>[];
    for (var number = first; number <= last; number++) {
      final window = await _window(windows!, locator.chapterIndex, number);
      if (window.window != number ||
          window.index.chapterKey != directory.chapterKey ||
          window.index.revision != directory.revision ||
          window.start != directory.start(number) ||
          window.end != directory.ends[number]) {
        return null;
      }
      final index = FlowTextIndex.window(
        content: window.content,
        chapterKey: directory.chapterKey,
        revision: directory.revision,
        start: window.start,
        chapterLength: directory.characterCount,
      );
      if (index.end != window.end) return null;
      final from = number == first
          ? FlowTextIndex.paragraphOffset(
              index.sourceText,
              range.start - index.start,
            )
          : 0;
      final to = number == last
          ? FlowTextIndex.paragraphOffset(
                  index.sourceText,
                  range.end - index.start - 1,
                ) +
                1
          : index.sourceText.length;
      if (!_validSlice(index.sourceText, from, to)) return null;
      pieces.add(index.sourceText.substring(from, to));
    }
    // 分窗契约精确保证原始 text 等于各窗口 text 以一个换行连接。
    return pieces.join('\n');
  }

  Future<FlowChapter> _chapter(int index) => _cached(
    _chapters,
    index,
    2,
    () => session is FlowSearchReadingSession
        ? (session as FlowSearchReadingSession).loadSearchChapter(index)
        : session.loadChapter(index),
  );

  Future<FlowChapterWindow> _window(
    FlowChapterWindowReader source,
    int chapter,
    int window,
  ) => _cached(
    _windows,
    (chapter, window),
    3,
    () => source.loadWindow(chapter, window),
  );

  Future<V> _cached<K, V>(
    Map<K, Future<V>> cache,
    K key,
    int limit,
    Future<V> Function() read,
  ) async {
    final existing = cache.remove(key);
    final pending = existing ?? read();
    cache[key] = pending;
    if (cache.length > limit) cache.remove(cache.keys.first);
    try {
      return await pending;
    } catch (_) {
      if (identical(cache[key], pending)) cache.remove(key);
      rethrow;
    }
  }

  String? _strictQuote(FlowTextIndex index, TextRange range) {
    if (index.validate(range) != TextRangeStatus.resolved ||
        range.end > index.end) {
      return null;
    }
    final from = FlowTextIndex.paragraphOffset(index.sourceText, range.start);
    final to =
        FlowTextIndex.paragraphOffset(index.sourceText, range.end - 1) + 1;
    return _validSlice(index.sourceText, from, to)
        ? index.sourceText.substring(from, to)
        : null;
  }

  bool _validSlice(String text, int from, int to) =>
      from >= 0 &&
      to <= text.length &&
      from < to &&
      _boundary(text, from) &&
      _boundary(text, to);

  bool _boundary(String text, int offset) =>
      offset == 0 ||
      offset == text.length ||
      !(text.codeUnitAt(offset - 1) >= 0xd800 &&
          text.codeUnitAt(offset - 1) <= 0xdbff &&
          text.codeUnitAt(offset) >= 0xdc00 &&
          text.codeUnitAt(offset) <= 0xdfff);
}
