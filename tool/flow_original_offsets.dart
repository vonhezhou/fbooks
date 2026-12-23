import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:html/dom.dart' as dom;

/// KF8 与托管 HTML 原版评估专用。只映射可见文字起点，不授予原件读取权限。
class FlowOriginalOffsets {
  FlowOriginalOffsets._(this._dom, this._source);

  final List<int?> _dom;
  final List<int?> _source;

  int? toDom(int source) =>
      source < 0 || source >= _dom.length ? null : _dom[source];

  int? toSource(int dom) =>
      dom < 0 || dom >= _source.length ? null : _source[dom];

  /// 与 epub_position.js 一致，宿主跳过不含公式的首标题。
  /// 按节点确定范围，避免把正文中同名的文字当成标题。
  static FlowOriginalOffsets? matchViewport(
    FlowChapter chapter,
    dom.Element body,
    String measured,
  ) {
    final text = body.text;
    if (text.length > EpubOriginalPosition.maxLength) return null;
    final title = body.querySelector('h1,h2,h3');
    if (title == null || title.querySelector('math') != null) {
      return measured == text ? match(chapter, text) : null;
    }
    var start = 0;
    final pending = <dom.Node>[body];
    while (pending.isNotEmpty) {
      final node = pending.removeLast();
      if (node == title) break;
      if (node is dom.Text) start += node.data.length;
      pending.addAll(node.nodes.reversed);
    }
    final end = start + title.text.length;
    if (text.replaceRange(start, end, '') != measured) return null;
    return _match(chapter, text, start, end);
  }

  /// body 按 DOM 顺序包含首标题，不包含浏览器绘制的列表编号。
  static FlowOriginalOffsets? match(FlowChapter chapter, String body) =>
      _match(chapter, body, 0, 0);

  static FlowOriginalOffsets? _match(
    FlowChapter chapter,
    String body,
    int skipStart,
    int skipEnd,
  ) {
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
    final skipped = skipEnd - skipStart;
    final original = List<int?>.filled(body.length - skipped, null);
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
        if (unit & 0xfc00 != 0xdc00 && (raw < skipStart || raw >= skipEnd)) {
          final visible = raw < skipStart ? raw : raw - skipped;
          dom[cursor] = visible;
          original[visible] = cursor;
        }
        cursor++;
      }
      return true;
    }

    if (!chapter.blocks.every(visit) ||
        cursor != source.length ||
        next != offsets.length ||
        original.every((offset) => offset == null)) {
      return null;
    }
    return FlowOriginalOffsets._(dom, original);
  }
}
