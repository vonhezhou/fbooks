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
  ConvertedFlowReadingSession(this.book, {this.registerFont});
  final ConvertedFlowBook book;
  final Future<void> Function(FlowEmbeddedFont)? registerFont;
  final _fonts = <String, Future<void>>{};
  var _closed = false;

  @override
  FlowDocument get document => book.document;

  void _checkOpen() {
    if (_closed) throw StateError('Converted flow session is closed');
  }

  @override
  Future<FlowChapter> loadChapter(int index) async {
    _checkOpen();
    final chapter = document.chapters[index];
    for (final font in chapter.embeddedFonts) {
      await _fonts.putIfAbsent(font.family, () async {
        try {
          await registerFont?.call(font);
        } catch (_) {
          // 字体不可用不阻断正文，沿用阅读器的系统字体回退。
        }
      });
    }
    _checkOpen();
    return chapter;
  }

  @override
  Future<FlowChapter> loadSearchChapter(int index) async {
    _checkOpen();
    final chapter = document.chapters[index];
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
    if (note != null) await loadChapter(target.chapterIndex);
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
