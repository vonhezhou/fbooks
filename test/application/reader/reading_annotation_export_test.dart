import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/application/reader/reading_annotation_export.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_reading_annotations.dart';

const book = Publication(
  id: 'book',
  source: LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Local',
  ),
  title: 'Book',
  format: PublicationFormat.text,
);
ReadingAnnotation mark(String id, AnnotationColor color, String note) =>
    ReadingAnnotation(
      id: id,
      publicationId: 'book',
      locator: TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        textRange: TextRange(
          chapterKey: 'body',
          revision: 'r1',
          start: 0,
          end: 2,
        ),
      ),
      quote: '原文',
      color: color,
      note: note,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

void main() {
  test('color and note filters combine and preserve record identity', () {
    final marks = [
      mark('a', AnnotationColor.blue, ''),
      mark('b', AnnotationColor.blue, 'Note'),
      mark('c', AnnotationColor.pink, 'Other'),
      mark('d', AnnotationColor.blue, '   '),
    ];
    expect(const ReadingAnnotationFilter().apply(marks), hasLength(4));
    expect(
      const ReadingAnnotationFilter(
        color: AnnotationColor.blue,
        notesOnly: true,
      ).apply(marks).map((a) => a.id),
      ['b'],
    );
    expect(
      const ReadingAnnotationFilter(notesOnly: true)
          .apply(marks)
          .map((a) => a.id),
      ['b', 'c'],
    );
  });
  test('export uses the same filter on a fresh repository snapshot', () async {
    final repository = MemoryReadingAnnotations()
      ..items.addAll([
        mark('a', AnnotationColor.blue, 'note'),
        mark('b', AnnotationColor.pink, 'other'),
      ]);
    final writer = _Writer();
    final useCase = ExportReadingAnnotations(
      publications: _Publications(book),
      annotations: repository,
      writer: writer,
    );
    expect(
      await useCase(
        'book',
        AnnotationExportFormat.json,
        filter: const ReadingAnnotationFilter(color: AnnotationColor.blue),
      ),
      isTrue,
    );
    expect(writer.items!.map((a) => a.id), ['a']);
    expect(writer.publication, same(book));
    expect(() => writer.items!.clear(), throwsUnsupportedError);
    expect(repository.items, hasLength(2));
  });
  test('missing books and failed reads do not open the save dialog', () async {
    final repository = MemoryReadingAnnotations();
    final writer = _Writer();
    final missing = ExportReadingAnnotations(
      publications: _Publications(null),
      annotations: repository,
      writer: writer,
    );
    await expectLater(
      missing('book', AnnotationExportFormat.json),
      throwsStateError,
    );
    expect(writer.calls, 0);
    repository.failLoad = true;
    final failed = ExportReadingAnnotations(
      publications: _Publications(book),
      annotations: repository,
      writer: writer,
    );
    await expectLater(
      failed('book', AnnotationExportFormat.json),
      throwsStateError,
    );
    expect(writer.calls, 0);
  });
}

class _Publications extends Fake implements PublicationRepository {
  _Publications(this.publication);
  final Publication? publication;
  @override
  Future<Publication?> findById(String id) async => publication;
}

class _Writer implements AnnotationExportWriter {
  Publication? publication;
  List<ReadingAnnotation>? items;
  int calls = 0;
  @override
  Future<bool> save(
    Publication publication,
    List<ReadingAnnotation> annotations,
    AnnotationExportFormat format, {
    Map<String, AnnotationResolution> resolutions = const {},
  }) async {
    calls++;
    this.publication = publication;
    items = annotations;
    return true;
  }
}
