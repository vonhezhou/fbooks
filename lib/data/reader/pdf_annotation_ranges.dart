import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:pdfrx/pdfrx.dart';

String pdfTextRevision(PdfPageText text) =>
    sha256.convert(utf8.encode(text.fullText)).toString();

PdfPageTextRange? resolvePdfTextRange(PdfTextRange range, PdfPageText text) {
  if (range.version != 1 ||
      range.pageNumber != text.pageNumber ||
      range.end > text.fullText.length ||
      range.end > text.charRects.length ||
      range.revision != pdfTextRevision(text)) {
    return null;
  }
  return PdfPageTextRange(pageText: text, start: range.start, end: range.end);
}

PdfPageLocator pdfSelectionLocator(List<PdfPageTextRange> selections) {
  if (selections.isEmpty) throw ArgumentError('Empty PDF selection');
  return PdfPageLocator(
    selections.first.pageNumber,
    textRanges: List.unmodifiable([
      for (final selection in selections)
        PdfTextRange(
          pageNumber: selection.pageNumber,
          revision: pdfTextRevision(selection.pageText),
          start: selection.start,
          end: selection.end,
        ),
    ]),
  );
}
