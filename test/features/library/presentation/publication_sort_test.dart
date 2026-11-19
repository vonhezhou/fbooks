import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/library/presentation/publication_browser_controls.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const source = LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Library',
  );
  final books = [
    Publication(
      id: 'first',
      source: source,
      title: 'Zulu',
      authors: ['Mira'],
      format: PublicationFormat.text,
      addedAt: DateTime(2026, 1, 3),
      lastReadAt: DateTime(2026, 1, 1),
    ),
    Publication(
      id: 'second',
      source: source,
      title: 'Alpha',
      authors: ['Zoe'],
      format: PublicationFormat.text,
      addedAt: DateTime(2026, 1, 1),
      lastReadAt: DateTime(2026, 1, 3),
    ),
    Publication(
      id: 'third',
      source: source,
      title: 'Middle',
      authors: ['Alex'],
      format: PublicationFormat.text,
      addedAt: DateTime(2026, 1, 2),
      lastReadAt: DateTime(2026, 1, 2),
    ),
  ];
  for (final (sort, expected) in [
    (PublicationSort.title, ['second', 'third', 'first']),
    (PublicationSort.author, ['third', 'first', 'second']),
    (PublicationSort.lastRead, ['first', 'third', 'second']),
    (PublicationSort.added, ['second', 'third', 'first']),
  ]) {
    test(
      'library $sort ordering uses the selected field in both directions',
      () {
        expect(
          filterPublications(books, sort: sort).map((book) => book.id),
          expected,
        );
        expect(
          filterPublications(
            books,
            sort: sort,
            sortDescending: true,
          ).map((book) => book.id),
          expected.reversed,
        );
        expect(books.map((book) => book.id), ['first', 'second', 'third']);
      },
    );
  }

  test('rating sort keeps unrated books last in both directions with deterministic title ties', () {
    Publication book(String title, int? rating) => Publication(
      id: title,
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
      title: title,
      format: PublicationFormat.text,
      userMetadata: PublicationMetadataOverrides(rating: rating),
    );
    final books = [book('Z', null), book('C', 5), book('B', 2), book('A', 5)];
    expect(
      filterPublications(
        books,
        sort: PublicationSort.rating,
      ).map((book) => book.title),
      ['B', 'A', 'C', 'Z'],
    );
    expect(
      filterPublications(
        books,
        sort: PublicationSort.rating,
        sortDescending: true,
      ).map((book) => book.title),
      ['A', 'C', 'B', 'Z'],
    );
  });
}
