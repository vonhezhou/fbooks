import 'package:fbooks/application/reader/flow_annotation_parts.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stable keys allow shifted chapter numbers but reject reordered or missing sources before per-chapter proof', () {
    final time = DateTime(2026);
    final annotation = ReadingAnnotation(
      id: 'one', publicationId: 'book', quote: 'aa\nbb', note: '',
      color: AnnotationColor.yellow, createdAt: time, updatedAt: time,
      locator: TextMultiChapterLocator([
        TextOffsetLocator(chapterIndex: 0, offset: 0, textRange: TextRange(chapterKey: 'a', revision: 'ra', start: 2, end: 4)),
        TextOffsetLocator(chapterIndex: 1, offset: 0, textRange: TextRange(chapterKey: 'b', revision: 'rb', start: 0, end: 2)),
      ]),
    );
    final shifted = flowAnnotationParts(annotation, chapterPositions: {'a': 3, 'b': 4})!;
    expect(shifted.map((p) => p.quote), ['aa', 'bb']);
    expect(shifted.map((p) => p.locator.textRange!.chapterKey), ['a', 'b']);
    expect(flowAnnotationParts(annotation, chapterPositions: {'a': 4, 'b': 3}), isNull);
    expect(flowAnnotationParts(annotation, chapterPositions: {'a': 3}), isNull);
  });
}
