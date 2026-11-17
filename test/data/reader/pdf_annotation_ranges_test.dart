import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/reader/pdf_annotation_ranges.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

PdfPageText page(String text, {int number = 1, int? rectCount}) => PdfPageText(
  pageNumber: number,
  fullText: text,
  charRects: List.filled(rectCount ?? text.length, const PdfRect(0, 10, 10, 0)),
  fragments: const [],
);

ReadingAnnotation annotation(ReadingLocator locator) => ReadingAnnotation(
  id: 'pdf',
  publicationId: 'book',
  locator: locator,
  quote: '原文',
  color: AnnotationColor.yellow,
  note: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  test(
    'PDF multi-page ranges round-trip UTF-16 and retain ordinary page locators',
    () {
      final first = page('正文 😀 target');
      final last = page('Second page', number: 2);
      final locator = pdfSelectionLocator([
        PdfPageTextRange(pageText: first, start: 3, end: 12),
        PdfPageTextRange(pageText: last, start: 0, end: 6),
      ]);
      final stored = ReadingLocatorCodec.encode(locator);
      expect(stored.type, 'pdf-text-range');
      final restored = ReadingLocatorCodec.decode(
        type: stored.type,
        value: stored.value,
      ) as PdfPageLocator;
      expect(restored.pageNumber, 1);
      expect(restored.textRanges, hasLength(2));
      expect(
        resolvePdfTextRange(restored.textRanges.first, first)!.text,
        '😀 target',
      );
      expect(
        resolvePdfTextRange(restored.textRanges.last, last)!.text,
        'Second',
      );
      expect(annotation(restored).locator, restored);
      final legacy = ReadingLocatorCodec.decode(
        type: 'pdf-page',
        value: '3',
      ) as PdfPageLocator;
      expect(legacy.pageNumber, 3);
      expect(legacy.textRanges, isEmpty);
      expect(ReadingLocatorCodec.encode(legacy).type, 'pdf-page');
    },
  );

  test('changed text, page mismatch and unavailable character boxes invalidate ranges', () {
    final text = page('original page');
    final locator = pdfSelectionLocator([
      PdfPageTextRange(pageText: text, start: 0, end: 8),
    ]);
    final range = locator.textRanges.single;
    expect(resolvePdfTextRange(range, page('modified page')), isNull);
    expect(
      resolvePdfTextRange(range, page('original page', number: 2)),
      isNull,
    );
    expect(
      resolvePdfTextRange(range, page('original page', rectCount: 4)),
      isNull,
    );
    expect(resolvePdfTextRange(range, page('')), isNull);
    expect(() => locator.textRanges.clear(), throwsUnsupportedError);
  });

  test('empty, invalid and unsupported ranges cannot create annotations', () {
    expect(() => pdfSelectionLocator([]), throwsArgumentError);
    for (final (start, end, version) in [(1, 1, 1), (-1, 2, 1), (0, 2, 2)]) {
      expect(
        () => PdfTextRange(
          pageNumber: 1,
          revision: 'r',
          start: start,
          end: end,
          version: version,
        ),
        throwsArgumentError,
      );
    }
    expect(() => annotation(const PdfPageLocator(1)), throwsArgumentError);
    final range = PdfTextRange(pageNumber: 2, revision: 'r', start: 0, end: 1);
    expect(
      () => annotation(PdfPageLocator(1, textRanges: [range])),
      throwsArgumentError,
    );
    expect(
      () => annotation(PdfPageLocator(2, textRanges: [range, range])),
      throwsArgumentError,
    );
    expect(
      () => ReadingLocatorCodec.decode(
        type: 'pdf-text-range',
        value: '{"page":1,"ranges":[]}',
      ),
      throwsFormatException,
    );
  });
}
