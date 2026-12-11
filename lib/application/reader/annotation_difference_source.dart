import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/content_difference.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class ContentSelection {
  const ContentSelection(this.chapterIndex, this.start, this.end);
  final int chapterIndex;
  final int start;
  final int end;
}

/// 正文读取、结构摘要及格式专属坐标转换属于可替换的 I/O 边界。
abstract interface class AnnotationDifferenceSource
    implements AnnotationEvidenceReader {
  Future<List<ContentChapterIdentity>> catalog({
    void Function()? checkCancelled,
  });
  Future<ContentChapter> chapter(int index);
  Future<ContentSelection?> selection(ReadingLocator locator);
  Future<ReadingLocator?> locator(ContentSelection selection);
  Future<void> close();
}

typedef AnnotationDifferenceSourceFactory =
    Future<AnnotationDifferenceSource> Function(
      Publication publication,
      PublicationVersion version,
    );
