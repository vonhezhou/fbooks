import 'package:fbooks/application/reader/flow_annotation_evidence_reader.dart';
import 'package:fbooks/application/reader/flow_page_index.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/webdav/page_progress.dart';
import 'package:fbooks/application/webdav/progress_point.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

/// 进度、书签和高亮共用同一份固定原件的定位规则。每次比较或确认后关闭。
class SyncDocument {
  SyncDocument(this.source, this.format, this._session, this._pages);

  final AnnotationSourceIdentity source;
  final SyncFormat format;
  final FlowReadingSession? _session;
  final ProgressPages? _pages;
  final _indices = <int, FlowTextIndex>{};

  AnnotationEvidenceReader get evidenceReader {
    final session = _session;
    if (session == null) throw ProgressFailure.unsupported;
    return FlowAnnotationEvidenceReader(session);
  }

  TextOffsetLocator highlightLocator(
    int chapter,
    String revision,
    int start,
    int end,
  ) {
    final chapters = _session?.document.chapters;
    if (chapters == null || chapter < 0 || chapter >= chapters.length) {
      throw ProgressFailure.invalid;
    }
    final key = chapters[chapter].sourceKey ?? 'chapter:$chapter';
    return TextOffsetLocator(
      chapterIndex: chapter,
      chapterId: key,
      offset: 0,
      textRange: TextRange(
        chapterKey: key,
        revision: revision,
        start: start,
        end: end,
      ),
    );
  }

  Future<FlowTextIndex> _index(int chapter) async {
    final session = _session;
    if (session == null ||
        chapter < 0 ||
        chapter >= session.document.chapters.length) {
      throw ProgressFailure.invalid;
    }
    if (_indices[chapter] case final cached?) return cached;
    final loaded = session is FlowSearchReadingSession
        ? await (session as FlowSearchReadingSession).loadSearchChapter(chapter)
        : await session.loadChapter(chapter);
    // 一组书签可能跨越全书，不长期持有全部章节。
    if (_indices.length >= 3) _indices.remove(_indices.keys.first);
    return _indices[chapter] = FlowTextIndex(loaded);
  }

  Future<ProgressPoint> local(ReadingLocator locator) async {
    if (_pages case final pages?) return pages.local(locator);
    if (locator is! TextOffsetLocator || locator.textRange == null) {
      throw ProgressFailure.unsupported;
    }
    final range = locator.textRange!;
    final current = await _index(locator.chapterIndex);
    if (current.validate(range) != TextRangeStatus.resolved) {
      throw ProgressFailure.unsupported;
    }
    return TextProgressPoint(
      format: format,
      digest: source.sha256,
      chapter: locator.chapterIndex,
      revision: range.revision,
      start: range.start,
    );
  }

  Future<ReadingLocator> resolve(ProgressPoint point) async {
    if (point.format != format || point.digest != source.sha256) {
      throw ProgressFailure.invalid;
    }
    if (_pages case final pages?) return pages.resolve(point);
    if (point is! TextProgressPoint) throw ProgressFailure.invalid;
    final current = await _index(point.chapter);
    if (point.revision != current.revision ||
        point.start < 0 ||
        point.start > current.end) {
      throw ProgressFailure.invalid;
    }
    return TextOffsetLocator(
      chapterIndex: point.chapter,
      chapterId: current.chapterKey,
      offset: 0,
      textRange: current.range(point.start, point.start),
    );
  }

  // 进度只涉及本地、基线、远端三处，调用前都已经核验。
  int? percentage(ProgressPoint? point) {
    if (point == null) return null;
    if (point is PageProgressPoint) {
      return (100 * point.page / point.count).floor();
    }
    point as TextProgressPoint;
    final length = _indices[point.chapter]!.end;
    return length == 0 ? 0 : (100 * point.start / length).floor();
  }

  double progression(ProgressPoint point) {
    if (point is PageProgressPoint) return point.page / point.count;
    point as TextProgressPoint;
    final current = _indices[point.chapter]!;
    final pages = FlowPageIndex(
      characterCounts: [
        for (final c in _session!.document.chapters)
          c.estimatedCharacterCount ?? c.text.length,
      ],
      charactersPerPage: 1,
    );
    return pages.progression(
      point.chapter,
      point.start / (current.end == 0 ? 1 : current.end),
    );
  }
}
