import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';

enum SourceCatalogCapability {
  search,
  sources,
  details,
  comicPages,
  text,
  serverDownloads,
}

/// 内置书源的可替换适配器；未声明的操作由注册表在外部 I/O 前拒绝。
abstract class SourceCatalogAdapter implements SourceCatalog {
  Set<SourceCatalogCapability> get capabilities;

  Never _unsupported() =>
      throw UnsupportedError('Source operation unavailable');
  @override
  Stream<CatalogSearchGroup> search(
    CatalogSearchRequest request,
    MansouImportCancellation cancellation,
  ) async* {
    _unsupported();
  }

  @override
  Future<List<CatalogRemoteSource>> sources(LibrarySource source) async =>
      _unsupported();
  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
    return book;
  }

  @override
  Future<List<String>> pages(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  ) async => _unsupported();
  @override
  Future<String> text(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  ) async => _unsupported();
  @override
  Future<MansouDownload> download(CatalogBook book) async => _unsupported();
  @override
  Future<List<MansouDownload>> existingDownloads(CatalogBook book) async =>
      _unsupported();
  @override
  Future<CatalogDownloadStatus> downloadStatus(
    CatalogBook book,
    MansouDownload download,
  ) async => _unsupported();
  @override
  Future<void> controlDownload(
    CatalogBook book,
    MansouDownload download,
    String action,
  ) async => _unsupported();
}

class SourceCatalogRegistry implements SourceCatalog {
  SourceCatalogRegistry(Map<LibrarySourceKind, SourceCatalogAdapter> adapters)
    : adapters = Map.unmodifiable(adapters);
  final Map<LibrarySourceKind, SourceCatalogAdapter> adapters;

  SourceCatalogAdapter _adapter(
    LibrarySource source,
    SourceCatalogCapability capability,
  ) {
    final adapter = adapters[source.kind];
    if (adapter == null || !adapter.capabilities.contains(capability)) {
      throw UnsupportedError(
        'Source ${source.kind.name} does not support ${capability.name}',
      );
    }
    return adapter;
  }

  void _checkBook(CatalogBook book, LibrarySource source) {
    if (book.source.id != source.id ||
        book.source.kind != source.kind ||
        book.source.endpoint != source.endpoint ||
        book.source.pluginManifest != source.pluginManifest) {
      throw StateError('Catalog returned a book from another source');
    }
  }

  @override
  Stream<CatalogSearchGroup> search(
    CatalogSearchRequest request,
    MansouImportCancellation cancellation,
  ) async* {
    cancellation.check();
    final source = request.source;
    final adapter = _adapter(source, SourceCatalogCapability.search);
    await for (final group in adapter.search(request, cancellation)) {
      cancellation.check();
      if (group.source.id != source.id ||
          group.source.kind != source.kind ||
          group.source.endpoint != source.endpoint ||
          group.source.pluginManifest != source.pluginManifest) {
        throw StateError('Catalog returned a group from another source');
      }
      final books = <CatalogBook>[];
      for (final book in group.books) {
        _checkBook(book, source);
        // 旧目录型漫画仍可保留元数据，但不能重新开放没有阅读后端的格式。
        if (book.format != PublicationFormat.comicDirectory) books.add(book);
      }
      yield CatalogSearchGroup(
        id: group.id,
        source: group.source,
        label: group.label,
        books: List.unmodifiable(books),
        navigation: List.unmodifiable(group.navigation),
        next: group.next,
        error: group.error,
        browseOnly: group.browseOnly,
      );
    }
  }

  @override
  Future<List<CatalogRemoteSource>> sources(LibrarySource source) async =>
      _adapter(source, SourceCatalogCapability.sources).sources(source);
  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
    if (book.format == PublicationFormat.comicDirectory) {
      throw UnsupportedError('Unreadable catalog format');
    }
    final result = await _adapter(
      book.source,
      SourceCatalogCapability.details,
    ).details(book, cancellation);
    cancellation.check();
    _checkBook(result, book.source);
    if (result.format == PublicationFormat.comicDirectory) {
      throw UnsupportedError('Unreadable catalog format');
    }
    return result;
  }

  @override
  Future<List<String>> pages(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
    final result = await _adapter(
      book.source,
      SourceCatalogCapability.comicPages,
    ).pages(book, chapter, cancellation);
    cancellation.check();
    return result;
  }

  @override
  Future<String> text(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
    final result = await _adapter(
      book.source,
      SourceCatalogCapability.text,
    ).text(book, chapter, cancellation);
    cancellation.check();
    return result;
  }

  @override
  Future<MansouDownload> download(CatalogBook book) async => _adapter(
    book.source,
    SourceCatalogCapability.serverDownloads,
  ).download(book);
  @override
  Future<List<MansouDownload>> existingDownloads(CatalogBook book) async =>
      _adapter(
        book.source,
        SourceCatalogCapability.serverDownloads,
      ).existingDownloads(book);
  @override
  Future<CatalogDownloadStatus> downloadStatus(
    CatalogBook book,
    MansouDownload download,
  ) async => _adapter(
    book.source,
    SourceCatalogCapability.serverDownloads,
  ).downloadStatus(book, download);
  @override
  Future<void> controlDownload(
    CatalogBook book,
    MansouDownload download,
    String action,
  ) async => _adapter(
    book.source,
    SourceCatalogCapability.serverDownloads,
  ).controlDownload(book, download, action);
}
