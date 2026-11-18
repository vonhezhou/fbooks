import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/library/presentation/publication_browser_controls.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
