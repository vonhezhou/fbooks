import 'dart:math' as math;

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

/// 一段已验证来源身份的正文；窗口或完整章都保留原章坐标。
class FlowBookSelectionPart {
  FlowBookSelectionPart({required this.content, required this.index}) {
    if (content.index < 0 ||
        index.chapterKey != (content.sourceKey ?? 'chapter:${content.index}') ||
        FlowTextIndex.normalize(content.text).length !=
            index.end - index.start) {
      throw ArgumentError('Selection part must match its source chapter');
    }
  }

  /// 初始载入与边界扩展采用同一份窗口快照校验。
  factory FlowBookSelectionPart.fromWindow({
    required FlowChapterWindow loaded,
    required FlowChapterWindowIndex directory,
    required FlowChapter header,
    required int window,
  }) {
    final chapter = header.index;
    if (directory.chapterIndex != chapter ||
        directory.chapterKey != (header.sourceKey ?? 'chapter:$chapter') ||
        loaded.window != window ||
        loaded.content.index != chapter ||
        loaded.index.chapterIndex != chapter ||
        loaded.index.characterCount != directory.characterCount ||
        loaded.index.chapterKey != directory.chapterKey ||
        loaded.index.revision != directory.revision ||
        loaded.start != directory.start(window) ||
        loaded.end != directory.ends[window] ||
        FlowTextIndex.normalize(loaded.content.text).length !=
            loaded.end - loaded.start) {
      throw const FormatException('Selection window changed source identity');
    }
    return FlowBookSelectionPart(
      content: loaded.content,
      index: FlowTextIndex.window(
        content: loaded.content,
        chapterKey: directory.chapterKey,
        revision: directory.revision,
        start: loaded.start,
        chapterLength: directory.characterCount,
      ),
    );
  }
  final FlowChapter content;
  final FlowTextIndex index;
}

/// 仅供活动选区排版的连续正文带，临时坐标不能作为书库定位保存。
class FlowBookSelectionBand {
  FlowBookSelectionBand({
    required this.key,
    required this.revision,
    required Iterable<FlowBookSelectionPart> parts,
    this.start = 0,
  }) : parts = List.unmodifiable(parts) {
    if (key.isEmpty || revision.isEmpty || this.parts.isEmpty || start < 0) {
      throw ArgumentError('Invalid selection band');
    }
    for (var i = 1; i < this.parts.length; i++) {
      final before = this.parts[i - 1];
      final after = this.parts[i];
      if (after.content.index < before.content.index ||
          (after.content.index == before.content.index &&
              (before.index.chapterKey != after.index.chapterKey ||
                  before.index.revision != after.index.revision ||
                  before.index.end != after.index.start))) {
        throw ArgumentError('Selection parts must be ordered and contiguous');
      }
    }
  }

  final String key;
  final String revision;
  final int start;
  final List<FlowBookSelectionPart> parts;

  /// 各来源原有的排版内容，正式与兼容入口分别沿用。
  late final contentParts = _renderContentParts();

  List<FlowChapter> _renderContentParts() {
    final groups = <List<FlowChapter>>[];
    for (final part in parts) {
      if (groups.isEmpty ||
          groups.last.last.index != part.content.index ||
          part.content.hasTransitionalHtml ||
          groups.last.last.hasTransitionalHtml) {
        groups.add([part.content]);
      } else {
        groups.last.add(part.content);
      }
    }
    return List.unmodifiable([
      for (final group in groups)
        if (group.length == 1)
          group.single
        else
          FlowChapter(
            index: group.first.index,
            title: group.first.title,
            sourceKey: group.first.sourceKey,
            text: group.map((p) => p.text).join('\n'),
            blocks: [for (final chapter in group) ...chapter.blocks],
            embeddedFonts: group.first.embeddedFonts,
            layoutFeatures: group.first.layoutFeatures,
          ),
    ]);
  }

  late final content = FlowChapter(
    index: parts.first.content.index,
    title: parts.first.content.title,
    sourceKey: key,
    text: parts.map((p) => p.content.text).join('\n'),
    blocks: [for (final p in parts) ...p.content.blocks],
    embeddedFonts: [for (final p in parts) ...p.content.embeddedFonts],
  );
  late final index = FlowTextIndex.window(
    content: content,
    chapterKey: key,
    revision: revision,
    start: start,
    chapterLength:
        start +
        FlowTextIndex.normalize(content.text).length +
        parts.last.index.chapterLength -
        parts.last.index.end,
  );

  /// 把临时范围还原为真实逐章范围，并逐字校验 SDK 引文。
  ({ReadingLocator locator, String quote})? selection(
    TextRange range,
    String selectedText,
  ) {
    if (index.validate(range) != TextRangeStatus.resolved ||
        range.start < start ||
        range.end > index.end ||
        range.start >= range.end) {
      return null;
    }
    final ranges = <TextOffsetLocator>[];
    final quotes = <String>[];
    var cursor = start;
    for (final part in parts) {
      final end = cursor + part.index.end - part.index.start;
      final from = math.max(cursor, range.start);
      final to = math.min(end, range.end);
      if (from < to) {
        final source = part.index.range(
          part.index.start + from - cursor,
          part.index.start + to - cursor,
        );
        quotes.add(part.index.textFor(source)!);
        if (ranges.isNotEmpty &&
            ranges.last.chapterIndex == part.content.index) {
          final previous = ranges.removeLast().textRange!;
          ranges.add(
            _locator(
              part,
              TextRange(
                chapterKey: previous.chapterKey,
                revision: previous.revision,
                start: previous.start,
                end: source.end,
              ),
            ),
          );
        } else {
          ranges.add(_locator(part, source));
        }
      }
      cursor = end;
    }
    final quote = quotes.join('\n');
    if (ranges.isEmpty ||
        FlowTextIndex.normalize(quote) !=
            FlowTextIndex.normalize(selectedText)) {
      return null;
    }
    return (
      locator: ranges.length == 1
          ? ranges.single
          : TextMultiChapterLocator(ranges),
      quote: quote,
    );
  }

  TextOffsetLocator _locator(FlowBookSelectionPart part, TextRange range) =>
      TextOffsetLocator(
        chapterIndex: part.content.index,
        offset: 0,
        chapterId: part.index.chapterKey,
        textRange: range,
      );

  /// 将可见阅读光标还原到真实章节，不向持久化层泄露临时身份。
  TextOffsetLocator position(int offset, {int? endOffset}) {
    if (offset < start || offset > index.end) throw RangeError.value(offset);
    var cursor = start;
    for (final part in parts) {
      final end = cursor + part.index.end - part.index.start;
      if (offset < end || identical(part, parts.last)) {
        final at = part.index.start + (offset - cursor).clamp(0, end - cursor);
        final to = endOffset == null
            ? at
            : math.min<int>(
                part.index.chapterLength,
                at + math.max<int>(0, endOffset - offset),
              );
        return _locator(
          part,
          TextRange(
            chapterKey: part.index.chapterKey,
            revision: part.index.revision,
            start: at,
            end: to,
          ),
        );
      }
      cursor = end;
    }
    throw StateError('Missing selection position');
  }

  /// 只投影当前正文带可见的来源范围，编辑和删除仍使用原来的单条记录。
  List<ReadingAnnotation> annotations(Iterable<ReadingAnnotation> source) {
    final result = <ReadingAnnotation>[];
    var cursor = start;
    for (final part in parts) {
      for (final annotation in source) {
        for (final locator in annotation.locator.textSegments) {
          final range = locator.textRange;
          if (range == null ||
              part.index.validate(range) != TextRangeStatus.resolved) {
            continue;
          }
          final from = math.max(part.index.start, range.start);
          final to = math.min(part.index.end, range.end);
          if (from >= to) continue;
          result.add(
            ReadingAnnotation(
              id: annotation.id,
              publicationId: annotation.publicationId,
              locator: TextOffsetLocator(
                chapterIndex: content.index,
                offset: 0,
                chapterId: key,
                textRange: index.range(
                  cursor + from - part.index.start,
                  cursor + to - part.index.start,
                ),
              ),
              quote: part.index.textFor(part.index.range(from, to))!,
              color: annotation.color,
              note: annotation.note,
              createdAt: annotation.createdAt,
              updatedAt: annotation.updatedAt,
            ),
          );
        }
      }
      cursor += part.index.end - part.index.start;
    }
    return result;
  }

  /// 读取相邻一窗或相邻完整章；读取失败／取消不会修改原正文带。
  Future<({FlowBookSelectionBand band, int coordinateShift})?> expand(
    FlowReadingSession session,
    int direction, {
    required bool Function() isActive,
    Future<FlowChapter> Function(int)? loadChapter,
  }) async {
    if (direction != -1 && direction != 1) throw ArgumentError.value(direction);
    if (!isActive()) return null;
    final edge = direction < 0 ? parts.first : parts.last;
    var chapter = edge.content.index;
    final reader = session is FlowChapterWindowReader
        ? session as FlowChapterWindowReader
        : null;
    var windows = reader?.chapterWindows(chapter);
    int? window;
    if (windows != null &&
        (windows.chapterKey != edge.index.chapterKey ||
            windows.revision != edge.index.revision ||
            windows.characterCount != edge.index.chapterLength)) {
      throw const FormatException('Selection source snapshot changed');
    }
    if (windows != null) {
      final previous = direction < 0
          ? windows.windowAt(edge.index.start)
          : windows.windowAt(math.max(edge.index.start, edge.index.end - 1));
      final next = previous + direction;
      if (next >= 0 && next < windows.ends.length) window = next;
    }
    if (window == null) {
      chapter += direction;
      if (chapter < 0 || chapter >= session.document.chapters.length) {
        return null;
      }
      windows = reader?.chapterWindows(chapter);
      if (windows != null) window = direction < 0 ? windows.ends.length - 1 : 0;
    }
    final FlowBookSelectionPart next;
    if (window != null && windows != null) {
      final loaded = await reader!.loadWindow(chapter, window);
      if (!isActive()) return null;
      next = FlowBookSelectionPart.fromWindow(
        loaded: loaded,
        directory: windows,
        header: session.document.chapters[chapter],
        window: window,
      );
    } else {
      final loaded = await (loadChapter ?? session.loadChapter)(chapter);
      if (!isActive()) return null;
      final header = session.document.chapters[chapter];
      if (loaded.index != chapter || loaded.sourceKey != header.sourceKey) {
        throw const FormatException(
          'Selection chapter changed source identity',
        );
      }
      next = FlowBookSelectionPart(
        content: loaded,
        index: FlowTextIndex(loaded),
      );
    }
    final length = next.index.end - next.index.start;
    final shift = direction < 0 ? math.max(0, length - start) : 0;
    return (
      band: FlowBookSelectionBand(
        key: key,
        revision: revision,
        start: direction < 0 ? math.max(0, start - length) : start,
        parts: direction < 0 ? [next, ...parts] : [...parts, next],
      ),
      coordinateShift: shift,
    );
  }
}
