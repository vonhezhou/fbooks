import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_original_offsets.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

abstract interface class Kf8PreviewSession implements FlowReadingSession {
  bool get canPreviewKf8;
  Future<Kf8Preview> openKf8(int index, bool Function() cancelled);
}

abstract interface class Kf8Preview implements EpubOriginal {
  FlowOriginalOffsets? get offsets;
  String get chapterKey;
  String get revision;
}

/// 预览只接续可见首字。标题、列表标记、未完整对齐的章节不猜测落点。
class Kf8PreviewPosition {
  Kf8PreviewPosition._(this.index, this.chapter, this.offsets, this.initial);

  static Kf8PreviewPosition? match(
    Kf8Preview preview,
    FlowChapter chapter,
    OriginalViewport view,
  ) {
    final offsets = preview.offsets;
    final index = FlowTextIndex(chapter);
    if (offsets == null ||
        !offsets.matchesBody(view.body) ||
        preview.chapterKey != index.chapterKey ||
        preview.revision != index.revision) {
      return null;
    }
    return Kf8PreviewPosition._(index, chapter.index, offsets, view);
  }

  Kf8PreviewPosition restored(
    int target,
    OriginalViewport? moved,
    OriginalViewport current,
  ) {
    offsets.verifySeek(target: target, moved: moved, reread: current);
    return Kf8PreviewPosition._(index, chapter, offsets, current);
  }

  final FlowTextIndex index;
  final int chapter;
  final FlowOriginalOffsets offsets;
  final OriginalViewport initial;

  int? restore(TextOffsetLocator target) {
    final range = target.textRange;
    if (range == null ||
        target.chapterIndex != chapter ||
        (target.chapterId != null && target.chapterId != index.chapterKey) ||
        index.validate(range) != TextRangeStatus.resolved) {
      return null;
    }
    return offsets.toDom(range.start);
  }

  TextOffsetLocator? resume(OriginalViewport view) {
    if (!offsets.matchesBody(view.body) ||
        view.size != initial.size ||
        view.scroll == initial.scroll ||
        view.start == initial.start) {
      return null;
    }
    final first = offsets.toSource(view.start);
    if (first == null || offsets.toDom(first) != view.start) return null;
    return TextOffsetLocator(
      chapterIndex: chapter,
      chapterId: index.chapterKey,
      offset: 0,
      textRange: index.range(first, first),
    );
  }
}
