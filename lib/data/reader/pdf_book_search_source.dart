import 'package:fbooks/application/reader/book_text_search.dart';
import 'package:pdfrx/pdfrx.dart';

class PdfBookSearchSource implements BookSearchSource {
  const PdfBookSearchSource(this.document);
  final PdfDocument document;

  @override
  int get sectionCount => document.pages.length;

  @override
  Future<BookSearchSection> loadSection(int index) async {
    final text = await document.pages[index].loadText();
    return BookSearchSection(index: index, text: text?.fullText ?? '');
  }
}
