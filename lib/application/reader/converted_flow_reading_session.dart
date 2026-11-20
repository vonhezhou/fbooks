import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class ConvertedFlowReadingSession
    implements
        FlowReadingSession,
        FlowSearchReadingSession,
        FlowLinkReadingSession,
        FlowAnchorReadingSession {
  ConvertedFlowReadingSession(this.book);
  final ConvertedFlowBook book;
  var _closed = false;

  @override
  FlowDocument get document => book.document;

  void _checkOpen() {
    if (_closed) throw StateError('Converted flow session is closed');
  }

  @override
  Future<FlowChapter> loadChapter(int index) async {
    _checkOpen();
    return document.chapters[index];
  }

  @override
  Future<FlowChapter> loadSearchChapter(int index) async {
    final chapter = await loadChapter(index);
    return FlowChapter(
      index: chapter.index,
      title: chapter.title,
      text: chapter.text,
      sourceKey: chapter.sourceKey,
    );
  }

  @override
  Future<FlowLinkContent?> loadLinkContent(FlowLinkTarget target) async {
    _checkOpen();
    if (target.chapterIndex < 0 ||
        target.chapterIndex >= document.chapters.length) {
      return null;
    }
    final anchor = target.anchor;
    var offset = 0;
    if (anchor?.isNotEmpty == true) {
      final positions = book.anchors[target.chapterIndex][anchor];
      if (positions == null || positions.length != 1) return null;
      offset = positions.single;
    }
    final note = book.footnotes[target.chapterIndex][anchor];
    if (target.isFootnote && note == null) return null;
    final index = FlowTextIndex(document.chapters[target.chapterIndex]);
    if (offset < 0 || offset > index.text.length) return null;
    return FlowLinkContent(
      footnote: note,
      locator: TextOffsetLocator(
        chapterIndex: target.chapterIndex,
        offset: 0,
        chapterId: index.chapterKey,
        textRange: index.range(offset, offset),
      ),
    );
  }

  @override
  Future<Map<String, int>> loadUniqueAnchors(int chapterIndex) async {
    _checkOpen();
    return Map.unmodifiable({
      for (final entry in book.anchors[chapterIndex].entries)
        if (entry.value.length == 1) entry.key: entry.value.single,
    });
  }

  @override
  Future<void> close() async {
    _closed = true;
  }
}
