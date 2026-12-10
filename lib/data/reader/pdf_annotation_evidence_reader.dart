import 'package:fbooks/data/reader/pdf_annotation_ranges.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:pdfrx/pdfrx.dart';

class PdfAnnotationEvidenceReader implements AnnotationEvidenceReader {
  PdfAnnotationEvidenceReader({
    required this.publicationId,
    required this.document,
    required this.identity,
    required this.isCurrent,
  });
  @override
  final String publicationId;
  final PdfDocument document;
  final AnnotationSourceIdentity? Function() identity;
  final bool Function() isCurrent;
  // 仅保留最近两页文本，并合并同页在途读取；长批次不保留整书文本。
  final _pages = <int, Future<PdfPageText>>{};

  @override
  Future<AnnotationSourceIdentity?> sourceIdentity() async =>
      isCurrent() ? identity() : null;

  @override
  Future<String?> readQuote(ReadingLocator locator) async {
    if (!isCurrent() ||
        locator is! PdfPageLocator ||
        locator.textRanges.length != 1) {
      return null;
    }
    final range = locator.textRanges.single;
    if (range.pageNumber != locator.pageNumber ||
        range.pageNumber > document.pages.length) {
      return null;
    }
    final existing = _pages.remove(range.pageNumber);
    final pending =
        existing ?? document.pages[range.pageNumber - 1].loadStructuredText();
    _pages[range.pageNumber] = pending;
    if (_pages.length > 2) _pages.remove(_pages.keys.first);
    final PdfPageText text;
    try {
      text = await pending;
    } catch (_) {
      if (identical(_pages[range.pageNumber], pending)) {
        _pages.remove(range.pageNumber);
      }
      rethrow;
    }
    if (!isCurrent() || resolvePdfTextRange(range, text) == null) return null;
    bool boundary(int offset) =>
        offset == 0 ||
        offset == text.fullText.length ||
        !(text.fullText.codeUnitAt(offset - 1) >= 0xd800 &&
            text.fullText.codeUnitAt(offset - 1) <= 0xdbff &&
            text.fullText.codeUnitAt(offset) >= 0xdc00 &&
            text.fullText.codeUnitAt(offset) <= 0xdfff);
    if (!boundary(range.start) || !boundary(range.end)) return null;
    return text.fullText.substring(range.start, range.end);
  }
}
