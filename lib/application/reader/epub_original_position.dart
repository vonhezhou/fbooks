import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

/// 只接受整章规范正文一致的 DOM。重复引文按原文顺序定位，不搜索首个同名段落。
class EpubOriginalPosition {
  EpubOriginalPosition._(this._index, this._chapter, this._initial);

  static const maxLength = 256 * 1024;
  final FlowTextIndex _index;
  final int _chapter;
  String get _body => _initial.body;
  final OriginalViewport _initial;

  static EpubOriginalPosition? match(
    FlowChapter chapter,
    OriginalViewport view,
  ) {
    if (chapter.sourceKey?.startsWith('epub:') != true ||
        chapter.text.length > maxLength ||
        view.body.isEmpty ||
        view.body.length > maxLength) {
      return null;
    }
    final index = FlowTextIndex(chapter);
    if (index.text.isEmpty ||
        FlowTextIndex.normalize(view.body) != index.text) {
      return null;
    }
    return EpubOriginalPosition._(index, chapter.index, view);
  }

  int? restore(TextOffsetLocator? locator) {
    final range = locator?.textRange;
    if (range == null ||
        locator!.chapterIndex != _chapter ||
        (locator.chapterId != null && locator.chapterId != _index.chapterKey) ||
        _index.validate(range) != TextRangeStatus.resolved ||
        range.start >= _index.end) {
      return null;
    }
    final offset = FlowTextIndex.paragraphOffset(_body, range.start);
    return (_body.codeUnitAt(offset) & 0xfc00) == 0xdc00 ? null : offset;
  }

  TextOffsetLocator? resume(
    OriginalViewport current, {
    required bool sameChapter,
  }) {
    final offset = current.start;
    if (current.body != _body ||
        offset < 0 ||
        offset >= _body.length ||
        _initial.size != current.size ||
        (sameChapter &&
            (_initial.scroll == current.scroll || _initial.start == offset))) {
      return null;
    }
    final start = FlowTextIndex.normalizedOffset(_body, offset);
    if (FlowTextIndex.paragraphOffset(_body, start) != offset ||
        (_body.codeUnitAt(offset) & 0xfc00) == 0xdc00) {
      return null;
    }
    return TextOffsetLocator(
      chapterIndex: _chapter,
      chapterId: _index.chapterKey,
      offset: 0,
      textRange: _index.range(start, start),
    );
  }
}

typedef OriginalViewport = ({
  String body,
  int start,
  (num, num) scroll,
  (num, num) size,
});
