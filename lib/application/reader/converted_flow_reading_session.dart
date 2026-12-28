import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class ConvertedFlowReadingSession
    implements
        FlowReadingSession,
        FlowSearchReadingSession,
        FlowLinkReadingSession,
        FlowAnchorReadingSession,
        FlowChapterWindowReader {
  ConvertedFlowReadingSession(this.book, {this.registerFont}) : _reader = null;

  /// 在已证明全文兼容后，为旧整书接口沿用原记录的章节身份。
  ConvertedFlowReadingSession.withChapterKeys(
    ConvertedFlowBook book, {
    required List<String> chapterKeys,
    this.registerFont,
  }) : _reader = null,
       book = _withKeys(book, chapterKeys);

  ConvertedFlowReadingSession.chapters(
    FlowChapterConversionArtifact artifact, {
    required List<String> chapterKeys,
    this.registerFont,
  }) : _reader = artifact.reader,
       book = _chapterBook(artifact, chapterKeys);

  static ConvertedFlowBook _chapterBook(
    FlowChapterConversionArtifact artifact,
    List<String> keys,
  ) {
    final index = artifact.result.index;
    return _withKeys(
      ConvertedFlowBook(
        document: index.document,
        anchors: index.anchors,
        footnotes: index.footnotes,
        chapterKeyPrefixes: index.chapterKeyPrefixes,
      ),
      keys,
    );
  }

  static ConvertedFlowBook _withKeys(
    ConvertedFlowBook book,
    List<String> keys,
  ) {
    if (keys.length != book.document.chapters.length ||
        keys.any((key) => key.isEmpty) ||
        keys.toSet().length != keys.length) {
      throw ArgumentError('Chapter identities must match the snapshot');
    }
    final renamed = {
      for (final (i, chapter) in book.document.chapters.indexed)
        chapter.sourceKey: keys[i],
    };
    return ConvertedFlowBook(
      document: FlowDocument(
        publicationId: book.document.publicationId,
        tableOfContents: book.document.tableOfContents,
        pageDirection: book.document.pageDirection,
        chapters: [
          for (final (i, chapter) in book.document.chapters.indexed)
            _withKey(chapter, keys[i]),
        ],
      ),
      anchors: book.anchors,
      footnotes: book.footnotes,
      chapterKeyPrefixes: Map.unmodifiable(
        book.chapterKeyPrefixes.map(
          (prefix, key) => MapEntry(prefix, renamed[key]!),
        ),
      ),
    );
  }

  final FlowChapterReader? _reader;
  Future<void>? _closing;

  static FlowChapter _withKey(FlowChapter chapter, String? key) => FlowChapter(
    index: chapter.index,
    title: chapter.title,
    text: chapter.text,
    sourceKey: key,
    blocks: chapter.blocks,
    inlines: chapter.inlines,
    embeddedFonts: chapter.embeddedFonts,
    hasMixedImages: chapter.hasMixedImages,
    requiresSpatialLayout: chapter.requiresSpatialLayout,
    layoutFeatures: chapter.layoutFeatures,
    estimatedCharacterCount: chapter.estimatedCharacterCount,
    transitionalHtml: chapter.transitionalHtml,
  );

  Future<FlowChapter> _chapter(int i) async {
    _checkOpen();
    final chapter = await _reader?.loadChapter(i) ?? document.chapters[i];
    _checkOpen();
    return _reader == null
        ? chapter
        : _withKey(chapter, document.chapters[i].sourceKey);
  }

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
  FlowChapterWindowIndex? chapterWindows(int chapter) {
    _checkOpen();
    final reader = _reader;
    final original = reader is FlowChapterWindowReader
        ? (reader as FlowChapterWindowReader).chapterWindows(chapter)
        : null;
    return original == null
        ? null
        : FlowChapterWindowIndex(
            chapterIndex: chapter,
            chapterKey: document.chapters[chapter].sourceKey!,
            revision: original.revision,
            ends: original.ends,
          );
  }

  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    _checkOpen();
    final reader = _reader;
    if (reader is! FlowChapterWindowReader) {
      throw StateError('No chapter windows');
    }
    final value = await (reader as FlowChapterWindowReader).loadWindow(
      chapter,
      window,
    );
    final content = _withKey(
      value.content,
      document.chapters[chapter].sourceKey,
    );
    await _registerFonts(content);
    _checkOpen();
    return FlowChapterWindow(
      index: chapterWindows(chapter)!,
      window: window,
      content: content,
    );
  }

  Future<void> _registerFonts(FlowChapter chapter) async {
    for (final font in chapter.embeddedFonts) {
      await _fonts.putIfAbsent(font.family, () async {
        try {
          await registerFont?.call(font);
        } catch (_) {
          // 字体不可用不阻断正文，沿用阅读器的系统字体回退。
        }
      });
    }
  }

  @override
  Future<FlowChapter> loadChapter(int index) async {
    _checkOpen();
    final chapter = await _chapter(index);
    await _registerFonts(chapter);
    _checkOpen();
    return chapter;
  }

  @override
  Future<FlowChapter> loadSearchChapter(int index) async {
    _checkOpen();
    final chapter = await _chapter(index);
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
    final chapter = note != null
        ? await loadChapter(target.chapterIndex)
        : await _chapter(target.chapterIndex);
    final index = FlowTextIndex(chapter);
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
  Future<void> close() {
    _closed = true;
    _fonts.clear();
    return _closing ??= _reader?.close() ?? Future.value();
  }
}
