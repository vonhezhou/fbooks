import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/sources/source_catalog_registry.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class LocalLibraryCatalog extends SourceCatalogAdapter {
  LocalLibraryCatalog(this.publications);
  final PublicationRepository publications;
  @override
  Set<SourceCatalogCapability> get capabilities => const {
    SourceCatalogCapability.search,
    SourceCatalogCapability.details,
  };
  CatalogBook _book(Publication book) => CatalogBook(
    source: book.source,
    key: book.id,
    title: book.title,
    authors: book.authors,
    format: book.format,
    description: book.description,
    cover: book.coverUri,
    publishedAt: book.publishedAt,
    tags: book.tags,
  );
  @override
  Stream<CatalogSearchGroup> search(
    CatalogSearchRequest request,
    MansouImportCancellation cancellation,
  ) async* {
    cancellation.check();
    final rows = await publications.listPublications();
    cancellation.check();
    final query = request.keyword.trim().toLowerCase();
    final books = rows
        .where((book) {
          if (book.source.kind != LibrarySourceKind.local ||
              book.source.id != request.source.id) {
            return false;
          }
          if (request.comics || request.novels) {
            final comic = book.format == PublicationFormat.comicArchive;
            if (!(comic && request.comics) &&
                !(!comic &&
                    book.format != PublicationFormat.audio &&
                    request.novels)) {
              return false;
            }
          }
          return book.title.toLowerCase().contains(query) ||
              book.authors.any(
                (author) => author.toLowerCase().contains(query),
              );
        })
        .map(_book)
        .toList();
    yield CatalogSearchGroup(
      id: request.source.id,
      source: request.source,
      label: request.source.name,
      books: books,
    );
  }

  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
    final current = await publications.findById(book.key);
    cancellation.check();
    if (current == null ||
        current.source.id != book.source.id ||
        current.source.kind != LibrarySourceKind.local) {
      throw StateError('Local publication unavailable');
    }
    return _book(current);
  }
}
