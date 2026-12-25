import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_original_offsets.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';

abstract interface class Kf8PreviewSession implements FlowReadingSession {
  bool get canPreviewKf8;
  Future<Kf8Preview> openKf8(int index, bool Function() cancelled);
}

abstract interface class Kf8Preview implements EpubOriginal {
  FlowOriginalOffsets? get offsets;
  String get chapterKey;
  String get revision;
}

extension Kf8OriginalPosition on Kf8Preview {
  EpubOriginalPosition? matchPosition(
    FlowChapter chapter,
    OriginalViewport view,
  ) {
    final mapping = offsets;
    final index = FlowTextIndex(chapter);
    if (mapping == null ||
        !mapping.matchesBody(view.body) ||
        chapterKey != index.chapterKey ||
        revision != index.revision) {
      return null;
    }
    return EpubOriginalPosition.mapped(index, chapter.index, view, mapping);
  }
}
