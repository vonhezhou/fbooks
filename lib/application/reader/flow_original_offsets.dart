import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:html/dom.dart' as dom;

enum _TextRole { body, heading, ignored }

/// 仅转换已核对的整章文字坐标，不授予原件读取权限。
class FlowOriginalOffsets {
  FlowOriginalOffsets._(this._dom, this._source, this._measured);

  final List<int?> _dom;
  final List<int?> _source;
  final String _measured;
  bool matchesBody(String body) => body == _measured;

  // iOS arm64 Profile 下，内联此处会让无映射表的 EPUB 在高亮投影时崩溃。
  // 保留调用边界，确保只有需要映射表的章节才读取它。
  @pragma('vm:never-inline')
  int? toDom(int source) =>
      source < 0 || source >= _dom.length ? null : _dom[source];

  int? toSource(int dom) =>
      dom < 0 || dom >= _source.length ? null : _source[dom];

  /// 宿主确认目标可见后，下一帧首字须稳定，允许像素取整。
  /// 失败时指出具体阶段，避免将后续回读误作首次定位成功。
  int verifySeek({
    required int target,
    required OriginalViewport? moved,
    required OriginalViewport? reread,
  }) {
    if (toDom(target) == null) throw StateError('目标没有 DOM 落点');
    if (moved == null) throw StateError('宿主未确认定位');
    if (!matchesBody(moved.body)) throw StateError('定位时正文变化');
    if (reread == null) throw StateError('缺少下一帧回读');
    if (!matchesBody(reread.body)) throw StateError('回读时正文变化');
    if (moved.size != reread.size) throw StateError('视口尺寸变化');
    if (moved.start != reread.start) throw StateError('首字不稳定');
    final first = toSource(reread.start);
    if (first == null || toDom(first) != reread.start) {
      throw StateError('首字无法双向映射');
    }
    if (first > target) throw StateError('首字晚于目标');
    return first;
  }

  /// 与 epub_position.js 一致，宿主跳过不含公式的首标题。
  /// 按节点确定范围，避免把正文中同名的文字当成标题。
  static FlowOriginalOffsets? matchViewport(
    FlowChapter chapter,
    dom.Element body,
    String measured,
  ) {
    final result = forViewport(chapter, body);
    return result != null && result.matchesBody(measured) ? result : null;
  }

  static FlowOriginalOffsets? forViewport(
    FlowChapter chapter,
    dom.Element body,
  ) {
    final heading = body.querySelector('h1,h2,h3');
    final title = heading?.querySelector('math') == null ? heading : null;
    // 与定位脚本使用同一文本节点顺序，排除样式和插图内部文字，不改变原始 DOM。
    final buffer = StringBuffer();
    var start = 0;
    var end = 0;
    var count = 0;
    var length = 0;
    const ignored = {'style', 'script', 'template', 'svg', 'title'};
    final pending = <(dom.Node, _TextRole)>[(body, _TextRole.body)];
    while (pending.isNotEmpty) {
      final (node, role) = pending.removeLast();
      if (node is dom.Text) {
        // 宿主先检查整棵树的预算，再跳过不参与定位的文字。
        length += node.data.length;
        if (++count > 4096 || length > EpubOriginalPosition.maxLength) {
          return null;
        }
        if (role == _TextRole.ignored) continue;
        buffer.write(node.data);
        if (role == _TextRole.heading) end = buffer.length;
        continue;
      }
      if (node is! dom.Element) continue;
      var childRole = role;
      if (ignored.contains(node.localName)) {
        childRole = _TextRole.ignored;
      } else if (node == title && role == _TextRole.body) {
        childRole = _TextRole.heading;
        start = end = buffer.length;
      }
      for (final child in node.nodes.reversed) {
        pending.add((child, childRole));
      }
    }
    final text = buffer.toString();
    if (start == end) return match(chapter, text);
    return _match(chapter, text, text.replaceRange(start, end, ''), start, end);
  }

  /// body 按 DOM 顺序包含首标题，不包含浏览器绘制的列表编号。
  static FlowOriginalOffsets? match(FlowChapter chapter, String body) =>
      _match(chapter, body, body, 0, 0);

  static FlowOriginalOffsets? _match(
    FlowChapter chapter,
    String body,
    String measured,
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
    return FlowOriginalOffsets._(dom, original, measured);
  }
}
