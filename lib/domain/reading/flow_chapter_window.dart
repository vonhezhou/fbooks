import 'package:fbooks/domain/reading/flow_document.dart';

/// 一个逻辑章节的窗口目录。坐标和 revision 始终属于完整章节。
class FlowChapterWindowIndex {
  FlowChapterWindowIndex({
    required this.chapterIndex,
    required this.chapterKey,
    required this.revision,
    required List<int> ends,
  }) : ends = List.unmodifiable(ends) {
    if (chapterIndex < 0 ||
        chapterKey.isEmpty ||
        revision.isEmpty ||
        ends.length < 2 ||
        ends.first <= 0 ||
        Iterable.generate(ends.length - 1).any((i) => ends[i] >= ends[i + 1])) {
      throw ArgumentError('Invalid chapter window index');
    }
  }

  final int chapterIndex;
  final String chapterKey;
  final String revision;
  final List<int> ends;
  int get characterCount => ends.last;
  int start(int window) => window == 0 ? 0 : ends[window - 1];

  int windowAt(int offset) {
    if (offset < 0 || offset > characterCount) throw RangeError.value(offset);
    var low = 0;
    var high = ends.length - 1;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (offset < ends[mid]) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    return low;
  }
}

/// 局部正文不能代替 loadChapter 返回的完整章节。
class FlowChapterWindow {
  const FlowChapterWindow({
    required this.index,
    required this.window,
    required this.content,
  });
  final FlowChapterWindowIndex index;
  final int window;
  final FlowChapter content;
  int get start => index.start(window);
  int get end => index.ends[window];
}

/// 可选的固定快照读取能力；不支持窗口的章返回空目录。
abstract interface class FlowChapterWindowReader {
  FlowChapterWindowIndex? chapterWindows(int chapter);
  Future<FlowChapterWindow> loadWindow(int chapter, int window);
}
