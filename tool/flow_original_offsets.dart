import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';

/// KF8 与托管 HTML 原版评估专用。只映射可见文字起点，不授予原件读取权限。
class FlowOriginalOffsets {
  FlowOriginalOffsets._(this._dom, this._source);

  final List<int?> _dom;
  final List<int?> _source;

  int? toDom(int source) =>
      source < 0 || source >= _dom.length ? null : _dom[source];

  int? toSource(int dom) =>
      dom < 0 || dom >= _source.length ? null : _source[dom];

  /// body 按 DOM 顺序包含首标题，不包含浏览器绘制的列表编号。
  static FlowOriginalOffsets? match(FlowChapter chapter, String body) {
    final key = chapter.sourceKey;
    if (key == null ||
        !(key.startsWith('mobi:') || key.startsWith('html:')) ||
        body.isEmpty ||
        body.length > EpubOriginalPosition.maxLength ||
        chapter.text.length > EpubOriginalPosition.maxLength ||
        flowBlocksText(chapter.blocks) != chapter.text) {
      return null;
    }

    final source = FlowTextIndex(chapter).text;
    final offsets = FlowTextIndex.paragraphOffsets(body);
    if (offsets.isEmpty) return null;
    final dom = List<int?>.filled(source.length, null);
    final original = List<int?>.filled(body.length, null);
    var cursor = 0;
    var next = 0;
    bool visit(FlowBlock block) {
      if (block.kind == FlowBlockKind.group) return block.children.every(visit);
      final end = cursor + FlowTextIndex.normalize(block.text).length;
      // 只跳过转换器已写进原文的标记，保留作者手写的圆点与数字。
      if (block.markerMode == FlowListMarkerMode.text && block.marker != null) {
        cursor += FlowTextIndex.normalize(block.marker! + block.markerSeparator)
            .length;
      }
      while (cursor < end) {
        if (next >= offsets.length) return false;
        final raw = offsets[next++];
        final unit = body.codeUnitAt(raw);
        if (unit != source.codeUnitAt(cursor)) return false;
        if (unit & 0xfc00 != 0xdc00) {
          dom[cursor] = raw;
          original[raw] = cursor;
        }
        cursor++;
      }
      return true;
    }

    if (!chapter.blocks.every(visit) ||
        cursor != source.length ||
        next != offsets.length) {
      return null;
    }
    return FlowOriginalOffsets._(dom, original);
  }
}
