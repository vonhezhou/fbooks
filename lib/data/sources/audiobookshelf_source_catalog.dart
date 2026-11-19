import 'package:fbooks/application/audiobookshelf/audiobookshelf_client.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/sources/source_catalog_registry.dart';

class AudiobookshelfSourceCatalog extends SourceCatalogAdapter {
  AudiobookshelfSourceCatalog(this.client);
  final AudiobookshelfClient client;
  @override
  Set<SourceCatalogCapability> get capabilities => const {
    SourceCatalogCapability.search,
    SourceCatalogCapability.details,
  };
  @override
  Stream<CatalogSearchGroup> search(
    CatalogSearchRequest request,
    MansouImportCancellation cancellation,
  ) async* {
    cancellation.check();
    final books = request.comics
        ? <CatalogBook>[]
        : await client.search(request.source, request.keyword, cancellation);
    cancellation.check();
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
  ) => client.details(book, cancellation);
}
