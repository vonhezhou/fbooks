import 'dart:math' as math;

import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

enum TextRangeStatus {
  resolved,
  unsupportedVersion,
  changedContent,
  missingChapter,
  unmapped,
}

/// 将格式适配器提供的章节文本与当前布局段落对应起来。
class FlowTextIndex {
  FlowTextIndex(FlowChapter chapter)
    : chapterKey = chapter.sourceKey ?? 'chapter:${chapter.index}',
      sourceText = chapter.text,
      start = 0,
      _wholeRevision = null,
      _wholeLength = null;

  /// 局部正文的坐标投影；revision 来自已经完整验证的章节目录。
  FlowTextIndex.window({
    required FlowChapter content,
    required this.chapterKey,
    required String revision,
    required this.start,
    required int chapterLength,
  }) : sourceText = content.text,
       _wholeRevision = revision,
       _wholeLength = chapterLength {
    if (start < 0 || chapterLength < start + normalize(content.text).length) {
      throw ArgumentError('Window exceeds chapter content');
    }
  }

  final String chapterKey;
  final String sourceText;
  late final String text = normalize(sourceText);
  final int start;
  final String? _wholeRevision;
  final int? _wholeLength;
  int get end => start + text.length;
  int get chapterLength => _wholeLength ?? text.length;
  late final String revision = _wholeRevision ?? _fingerprint(text);

  // 与原 ECMAScript \s、NBSP 及对象占位符规则完全相同，保持既有 locator 修订。
  static bool _isIgnored(int unit) =>
      unit == 0x20 ||
      unit >= 0x09 && unit <= 0x0d ||
      unit == 0x00a0 ||
      unit == 0x1680 ||
      unit >= 0x2000 && unit <= 0x200a ||
      unit == 0x2028 ||
      unit == 0x2029 ||
      unit == 0x202f ||
      unit == 0x205f ||
      unit == 0x3000 ||
      unit == 0xfeff ||
      unit == 0xfffc;

  static String normalize(String value) {
    var from = 0;
    StringBuffer? output;
    for (var i = 0; i < value.length; i++) {
      if (!_isIgnored(value.codeUnitAt(i))) continue;
      output ??= StringBuffer();
      if (i > from) output.write(value.substring(from, i));
      from = i + 1;
    }
    if (output == null) return value;
    if (from < value.length) output.write(value.substring(from));
    return output.toString();
  }

  TextRange range(int start, int end) {
    if (start < this.start || end < start || end > this.end) {
      throw RangeError('Text range exceeds chapter content');
    }
    return TextRange(
      chapterKey: chapterKey,
      revision: revision,
      start: start,
      end: end,
    );
  }

  /// 将正文选择容器的原始字符范围映射为稳定范围，完整文本不一致时拒绝映射。
  TextRange? selectionRange(
    List<String> paragraphs,
    int start,
    int end,
    String selectedText,
  ) {
    final lower = math.min(start, end);
    final upper = math.max(start, end);
    final rendered = paragraphs.join();
    if (lower < 0 || upper <= lower || normalize(rendered) != text) return null;
    final quote = normalize(selectedText);
    final ranges = <(int, int)>{};
    final endings = _selectionOffsets(paragraphs, upper);
    for (final from in _selectionOffsets(paragraphs, lower)) {
      for (final to in endings) {
        if (from < to && text.substring(from, to) == quote) {
          ranges.add((from, to));
        }
      }
    }
    if (ranges.length != 1) return null;
    final (from, to) = ranges.single;
    return range(this.start + from, this.start + to);
  }

  Set<int> _selectionOffsets(List<String> paragraphs, int offset) {
    final result = <int>{};
    var selectableOffset = 0;
    var canonicalOffset = 0;
    for (final paragraph in paragraphs) {
      // Text.rich 的段落选择代理会归一化内部片段偏移，直接 RichText
      // 仍可能报告段落内偏移。只保留能与实际选文唯一对应的坐标候选。
      final selectableText = paragraph.replaceAll('\ufffc', '');
      final local = offset - selectableOffset;
      if (local >= 0 && local <= selectableText.length) {
        result.add(canonicalOffset + normalizedOffset(selectableText, local));
      }
      var fragmentStart = 0;
      // Flutter 将占位前后的文字注册为不同片段。端点使用整段偏移，
      // 前序片段长度只累计可选文字，因此不能直接删掉占位后截取字符串。
      for (final fragment in paragraph.split('\ufffc')) {
        final fragmentEnd = fragmentStart + fragment.length;
        if (fragment.isNotEmpty &&
            offset >= selectableOffset + fragmentStart &&
            offset <= selectableOffset + fragmentEnd) {
          result.add(
            canonicalOffset +
                normalizedOffset(paragraph, offset - selectableOffset),
          );
        }
        selectableOffset += fragment.length;
        fragmentStart = fragmentEnd + 1;
      }
      canonicalOffset += normalize(paragraph).length;
    }
    return result;
  }

  /// 返回原文引文，保留范围内部的换行与空格。
  String? textFor(TextRange range) {
    if (validate(range) != TextRangeStatus.resolved) return null;
    if (range.start < start || range.end > end) return null;
    if (range.start == range.end) return '';
    return sourceText.substring(
      paragraphOffset(sourceText, range.start - start),
      paragraphOffset(sourceText, range.end - start - 1) + 1,
    );
  }

  TextRangeStatus validate(TextRange range) {
    if (range.version != 1) return TextRangeStatus.unsupportedVersion;
    if (range.chapterKey != chapterKey) return TextRangeStatus.missingChapter;
    if (range.revision != revision) return TextRangeStatus.changedContent;
    if (range.end > chapterLength) return TextRangeStatus.unmapped;
    return TextRangeStatus.resolved;
  }

  /// 仅映射与适配器规范文本完整一致的布局，避免重复文本和隐藏节点造成误定位。
  List<int?> mapParagraphs(
    List<String> paragraphs, {
    int leadingParagraphs = 0,
  }) {
    final leading = leadingParagraphs.clamp(0, paragraphs.length);
    var cursor = 0;
    final offsets = List<int?>.filled(leading, null, growable: true);
    for (final paragraph in paragraphs.skip(leading)) {
      final normalized = normalize(paragraph);
      if (normalized.isEmpty) {
        offsets.add(null);
        continue;
      }
      if (!text.startsWith(normalized, cursor)) {
        return List.filled(paragraphs.length, null);
      }
      offsets.add(start + cursor);
      cursor += normalized.length;
    }
    return cursor == text.length
        ? offsets
        : List.filled(paragraphs.length, null);
  }

  static int normalizedOffset(String paragraph, int offset) =>
      normalize(paragraph.substring(0, offset.clamp(0, paragraph.length)))
          .length;

  /// 批量投影多个高亮时只扫描一次原文。
  static List<int> paragraphOffsets(String paragraph) => [
    for (var i = 0; i < paragraph.length; i++)
      if (!_isIgnored(paragraph.codeUnitAt(i))) i,
  ];

  static int paragraphOffset(String paragraph, int normalizedOffset) {
    var count = 0;
    for (var offset = 0; offset < paragraph.length; offset++) {
      if (_isIgnored(paragraph.codeUnitAt(offset))) continue;
      if (count == normalizedOffset) return offset;
      count++;
    }
    return paragraph.length;
  }

  static String _fingerprint(String text) {
    var first = 0x811c9dc5;
    var second = 5381;
    for (final unit in text.codeUnits) {
      first = ((first ^ unit) * 0x01000193) & 0xffffffff;
      second = ((second * 33) ^ unit) & 0xffffffff;
    }
    return '${text.length}-${first.toRadixString(16)}-${second.toRadixString(16)}';
  }
}
