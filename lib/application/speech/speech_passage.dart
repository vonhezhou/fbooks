import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class SpeechPassage {
  const SpeechPassage(this.text, this.locator);
  final String text;
  final TextOffsetLocator locator;
}

/// 保留原文空白，在句末、换行或有界长度处分段。坐标始终来自正文索引。
List<SpeechPassage> speechPassages(FlowChapter chapter) {
  final index = FlowTextIndex(chapter);
  final result = <SpeechPassage>[];
  var start = 0;
  var canonical = 0;
  void append(int end) {
    final text = chapter.text.substring(start, end);
    final length = FlowTextIndex.normalize(text).length;
    if (length > 0) {
      result.add(
        SpeechPassage(
          text.replaceAll('\ufffc', '').trim(),
          TextOffsetLocator(
            chapterIndex: chapter.index,
            offset: 0,
            chapterId: chapter.sourceKey,
            textRange: index.range(canonical, canonical + length),
          ),
        ),
      );
    }
    canonical += length;
    start = end;
  }

  for (var offset = 0; offset < chapter.text.length; offset++) {
    final unit = chapter.text.codeUnitAt(offset);
    // 长句边界避开 UTF-16 代理对。
    final highSurrogate = unit >= 0xd800 && unit <= 0xdbff;
    if ('。！？!?\n'.contains(chapter.text[offset]) ||
        (unit == 46 &&
            (offset + 1 == chapter.text.length ||
                RegExp(r'\s').hasMatch(chapter.text[offset + 1]))) ||
        (offset - start >= 279 && !highSurrogate)) {
      append(offset + 1);
    }
  }
  append(chapter.text.length);
  return result;
}
