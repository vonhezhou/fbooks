import 'package:fbooks/application/reader/flow_original_offsets.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';

/// 只接受整章规范正文一致的 DOM。重复引文按原文顺序定位，不搜索首个同名段落。
class EpubOriginalPosition {
  EpubOriginalPosition._(this._index, this._chapter, this._initial)
    : _mapping = null;

  EpubOriginalPosition.mapped(
    this._index,
    this._chapter,
    this._initial,
    FlowOriginalOffsets mapping,
  ) : _mapping = mapping;

  final FlowOriginalOffsets? _mapping;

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

  bool matchesLocator(TextOffsetLocator locator) {
    final range = locator.textRange;
    return range != null &&
        locator.chapterIndex == _chapter &&
        (locator.chapterId == null || locator.chapterId == _index.chapterKey) &&
        _index.validate(range) == TextRangeStatus.resolved &&
        range.start < _index.end;
  }

  int? restore(TextOffsetLocator? locator) {
    if (locator == null || !matchesLocator(locator)) return null;
    final offset = _domStart(locator.textRange!.start);
    return offset != null && _boundary(offset) ? offset : null;
  }

  bool matchesBody(String body) => body == _body;

  bool _boundary(int offset) =>
      offset == _body.length || (_body.codeUnitAt(offset) & 0xfc00) != 0xdc00;

  ({TextOffsetLocator locator, String quote})? selection(
    String body,
    int start,
    int end,
  ) {
    if (body != _body ||
        start < 0 ||
        end > body.length ||
        start >= end ||
        !_boundary(start) ||
        !_boundary(end)) {
      return null;
    }
    final from = FlowTextIndex.normalizedOffset(body, start);
    final to = FlowTextIndex.normalizedOffset(body, end);
    if (from == to) return null;
    // KF8 的首标题和自动列表标记只存在于标准正文，不能直接套用 DOM 下标。
    final first = _mapping == null ? from : _mapping.toSource(_offsets[from]);
    if (first == null) return null;
    final last = first + to - from;
    if (_mapping != null && _domEnd(last) != _offsets[to - 1] + 1) return null;
    final range = _index.range(first, last);
    return (
      locator: TextOffsetLocator(
        chapterIndex: _chapter,
        chapterId: _index.chapterKey,
        offset: 0,
        textRange: range,
      ),
      quote: _index.textFor(range)!,
    );
  }

  late final _offsets = FlowTextIndex.paragraphOffsets(_body);

  int? _domStart(int start) =>
      _mapping == null ? _offsets[start] : _mapping.toDom(start);

  // 映射表只存 Unicode 字符起点，末尾代理对须整体纳入。
  int? _domEnd(int end) {
    if (end <= 0 || end > _index.end) return null;
    if (_mapping == null) return _offsets[end - 1] + 1;
    final width = (_index.text.codeUnitAt(end - 1) & 0xfc00) == 0xdc00 ? 2 : 1;
    final start = _mapping.toDom(end - width);
    return start == null ? null : start + width;
  }

  /// 通道只接收起止偏移和颜色编号，不发送笔记、引文或标识符。
  List<int> highlights(Iterable<ReadingHighlight> items) {
    return [
      for (final segment in _segments(items).take(4096)) ...[
        segment.start,
        segment.end,
        segment.item.color.index,
      ],
    ];
  }

  Iterable<ResolvedReadingHighlight> matchingHighlights(
    Iterable<ReadingHighlight> items,
    List<(int, int)> hits,
  ) sync* {
    for (final segment in _segments(items).take(4096)) {
      final item = segment.item;
      if (item is ResolvedReadingHighlight &&
          hits.contains((segment.start, segment.end))) {
        yield item;
      }
    }
  }

  Iterable<({int start, int end, ReadingHighlight item})> _segments(
    Iterable<ReadingHighlight> items,
  ) sync* {
    for (final item in items) {
      for (final segment in item.locator.textSegments) {
        final range = segment.textRange;
        if (segment.chapterIndex != _chapter ||
            (segment.chapterId != null &&
                segment.chapterId != _index.chapterKey) ||
            range == null ||
            range.start >= range.end ||
            _index.validate(range) != TextRangeStatus.resolved) {
          continue;
        }
        final start = _domStart(range.start);
        final end = _domEnd(range.end);
        if (start == null || end == null || start >= end) continue;
        if (!_boundary(start) || !_boundary(end)) continue;
        yield (start: start, end: end, item: item);
      }
    }
  }

  TextOffsetLocator? resume(
    OriginalViewport current, {
    required bool sameChapter,
    bool jumped = false,
  }) {
    if (_initial.size != current.size ||
        // 跨章跳回入口章时，初始视口已经是跳转后的落点。
        (sameChapter &&
            !jumped &&
            (_initial.scroll == current.scroll ||
                _initial.start == current.start))) {
      return null;
    }
    return visiblePosition(current);
  }

  // 显式添加书签时，即使用户未滚动也要记录当前可见原文。
  TextOffsetLocator? visiblePosition(OriginalViewport current) {
    final offset = current.start;
    if (current.body != _body || offset < 0 || offset >= _body.length) {
      return null;
    }
    final start = _mapping == null
        ? FlowTextIndex.normalizedOffset(_body, offset)
        : _mapping.toSource(offset);
    if (start == null ||
        start >= _index.end ||
        _domStart(start) != offset ||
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
