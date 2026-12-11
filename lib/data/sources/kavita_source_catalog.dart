import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/sources/source_catalog_registry.dart';

class KavitaSourceCatalog extends SourceCatalogAdapter {
  KavitaSourceCatalog(this.client);
  final KavitaClient client;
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
    final page = request.next == null ? 1 : int.parse(request.next!);
    final result = await client.search(
      request.source,
      request.keyword,
      cancellation,
      page: page,
    );
    cancellation.check();
    yield CatalogSearchGroup(
      id: request.source.id,
      source: request.source,
      label: request.source.name,
      books: result.books
          .where((book) => !request.comics || book.isComic)
          .where((book) => !request.novels || !book.isComic)
          .toList(),
      next: result.next?.toString(),
    );
  }

  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) => client.details(book, cancellation);
}
