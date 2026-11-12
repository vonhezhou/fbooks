import 'dart:isolate';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

abstract interface class BookSearchSource {
  int get sectionCount;
  Future<BookSearchSection> loadSection(int index);
}

class BookSearchSection {
  const BookSearchSection({
    required this.index,
    required this.text,
    this.chapter,
  });

  final int index;
  final String text;
  final FlowChapter? chapter;
}

class FlowBookSearchSource implements BookSearchSource {
  const FlowBookSearchSource(this.session);
  final FlowReadingSession session;

  @override
  int get sectionCount => session.document.chapters.length;

  @override
  Future<BookSearchSection> loadSection(int index) async {
    final reader = session;
    final chapter = reader is FlowSearchReadingSession
        ? await (reader as FlowSearchReadingSession).loadSearchChapter(index)
        : await reader.loadChapter(index);
    return BookSearchSection(
      index: index,
      text: chapter.text,
      chapter: chapter,
    );
  }
}

class BookSearchHit {
  const BookSearchHit({
    required this.locator,
    required this.sectionIndex,
    required this.snippet,
    required this.start,
    required this.end,
    this.chapterTitle,
  });

  final ReadingLocator locator;
  final int sectionIndex;
  final String? chapterTitle;
  final String snippet;
  final int start;
  final int end;
}

class BookSearchRequest {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

class BookSearchUpdate {
  const BookSearchUpdate(
    this.hits,
    this.scannedSections, {
    this.limited = false,
  });
  final List<BookSearchHit> hits;
  final int scannedSections;
  final bool limited;
}

class BookTextSearch {
  const BookTextSearch();
  static const resultLimit = 1000;

  Stream<BookSearchUpdate> search(
    BookSearchSource source,
    String query,
    BookSearchRequest request,
  ) async* {
    final term = query.trim();
    if (term.isEmpty || request.isCancelled) return;
    var count = 0;
    for (var index = 0; index < source.sectionCount; index++) {
      if (request.isCancelled) return;
      final section = await source.loadSection(index);
      if (request.isCancelled) return;
      final remaining = resultLimit - count;
      // 匹配、规范坐标和摘要都在工作 isolate 内计算，超长章节不占用 UI 帧。
      final hits = await Isolate.run(() => _findHits(section, term, remaining));
      if (request.isCancelled) return;
      count += hits.length;
      final limited = count >= resultLimit;
      yield BookSearchUpdate(hits, index + 1, limited: limited);
      if (limited) return;
    }
  }
}

List<BookSearchHit> _findHits(
  BookSearchSection section,
  String term,
  int limit,
) {
  final pattern = RegExp(
    RegExp.escape(term),
    caseSensitive: false,
    unicode: true,
  );
  final text = section.text;
  final chapter = section.chapter;
  final index = chapter == null ? null : FlowTextIndex(chapter);
  final hits = <BookSearchHit>[];
  var sourceCursor = 0;
  var normalizedCursor = 0;
  for (final match in pattern.allMatches(text)) {
    if (hits.length >= limit) break;
    ReadingLocator locator = PdfPageLocator(section.index + 1);
    if (index != null) {
      normalizedCursor += FlowTextIndex.normalize(
        text.substring(sourceCursor, match.start),
      ).length;
      final end = normalizedCursor + FlowTextIndex.normalize(match[0]!).length;
      locator = TextOffsetLocator(
        chapterIndex: section.index,
        chapterId: index.chapterKey,
        offset: 0,
        textRange: index.range(normalizedCursor, end),
      );
      normalizedCursor = end;
      sourceCursor = match.end;
    }
    var snippetStart = (match.start - 40).clamp(0, text.length);
    var snippetEnd = (match.end + 60).clamp(0, text.length);
    // 摘要截断不得拆开 UTF-16 代理对。
    if (snippetStart > 0 && _lowSurrogate(text.codeUnitAt(snippetStart))) {
      snippetStart--;
    }
    if (snippetEnd < text.length &&
        _lowSurrogate(text.codeUnitAt(snippetEnd))) {
      snippetEnd++;
    }
    hits.add(
      BookSearchHit(
        locator: locator,
        sectionIndex: section.index,
        chapterTitle: chapter?.title,
        snippet:
            '${snippetStart > 0 ? '…' : ''}'
            '${text.substring(snippetStart, snippetEnd).replaceAll(RegExp(r'\s+'), ' ')}'
            '${snippetEnd < text.length ? '…' : ''}',
        start: match.start,
        end: match.end,
      ),
    );
  }
  return hits;
}

bool _lowSurrogate(int unit) => unit >= 0xdc00 && unit <= 0xdfff;
