import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/webdav/progress_point.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/comic_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

typedef LoadProgressPages = Future<ProgressPages> Function(
  Publication book,
  MansouImportCancellation cancel,
);

class ProgressPages {
  ProgressPages.pdf(this.source, this.count) : comic = null;
  ProgressPages.cbz(this.source, ComicDocument document)
    : comic = document,
      count = document.pages.length;
  final AnnotationSourceIdentity source;
  final int count;
  final ComicDocument? comic;

  PageProgressPoint point(int page) {
    if (page < 1 || page > count) throw ProgressFailure.invalid;
    final document = comic;
    final fingerprint = document?.pages[page - 1].fingerprint;
    if (document != null &&
        (document.revision == null || fingerprint == null)) {
      throw ProgressFailure.unsupported;
    }
    return PageProgressPoint(
      digest: source.sha256,
      format: document == null ? SyncFormat.pdf : SyncFormat.cbz,
      page: page,
      count: count,
      order: document?.revision,
      fingerprint: fingerprint,
    );
  }

  PageProgressPoint local(ReadingLocator locator) {
    if (comic == null &&
        locator is PdfPageLocator &&
        locator.textRanges.isEmpty) {
      return point(locator.pageNumber);
    }
    if (comic != null &&
        locator is ComicPageLocator &&
        locator.chapterId == null) {
      final current = point(locator.pageIndex + 1);
      if (current.order == locator.documentRevision &&
          current.fingerprint == locator.pageFingerprint) {
        return current;
      }
    }
    throw ProgressFailure.unsupported;
  }

  ReadingLocator resolve(ProgressPoint saved) {
    if (saved is! PageProgressPoint || saved != point(saved.page)) {
      throw ProgressFailure.invalid;
    }
    return comic == null
        ? PdfPageLocator(saved.page)
        : ComicPageLocator(
            saved.page - 1,
            documentRevision: saved.order,
            pageFingerprint: saved.fingerprint,
          );
  }
}
