import 'package:fbooks/application/reader/book_text_search.dart';
import 'package:fbooks/data/reader/pdf_book_search_source.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

void main() {
  test('loads PDF text lazily and preserves page identity through image-only pages', () async {
    final image = _Page(null);
    final text = _Page(PdfPageRawText('PDF target', const []));
    final source = PdfBookSearchSource(_Document([image, text]));
    expect(source.sectionCount, 2);
    expect(image.loads, 0);
    expect(text.loads, 0);
    final updates = await const BookTextSearch()
        .search(source, 'target', BookSearchRequest())
        .toList();
    expect(updates.first.hits, isEmpty);
    final hit = updates.last.hits.single;
    expect((hit.locator as PdfPageLocator).pageNumber, 2);
    expect((hit.start, hit.end), (4, 10));
    expect(image.loads, 1);
    expect(text.loads, 1);
  });

  test('image-only PDFs complete with no text matches', () async {
    final source = PdfBookSearchSource(_Document([_Page(null)]));
    final result = await const BookTextSearch()
        .search(source, 'target', BookSearchRequest())
        .single;
    expect(result.hits, isEmpty);
    expect(result.scannedSections, 1);
  });

  test('PDF extraction failures propagate for retry', () async {
    final source = PdfBookSearchSource(_Document([_Page(null, fail: true)]));
    await expectLater(source.loadSection(0), throwsStateError);
  });
}

class _Document extends Fake implements PdfDocument {
  _Document(this.pages);
  @override
  final List<PdfPage> pages;
}

class _Page extends Fake implements PdfPage {
  _Page(this.text, {this.fail = false});
  final PdfPageRawText? text;
  final bool fail;
  int loads = 0;
  @override
  Future<PdfPageRawText?> loadText() async {
    loads++;
    if (fail) throw StateError('PDF text extraction failed');
    return text;
  }
}
