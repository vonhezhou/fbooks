import 'dart:typed_data';

import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/comic_document.dart';

class KavitaComicSessionFactory
    implements CancellableComicReaderSessionFactory {
  const KavitaComicSessionFactory(this.local, this.client);
  final ComicReaderSessionFactory local;
  final KavitaClient client;

  @override
  Future<ComicReaderSession> open(
    Publication publication, {
    MansouImportCancellation? cancellation,
  }) async {
    cancellation ??= MansouImportCancellation();
    cancellation.check();
    if (publication.source.kind != LibrarySourceKind.kavita ||
        publication.assets.any((a) => a.kind.isReadableLocalFile)) {
      return local is CancellableComicReaderSessionFactory
          ? (local as CancellableComicReaderSessionFactory).open(
              publication,
              cancellation: cancellation,
            )
          : local.open(publication);
    }
    final book = catalogBookFromPublication(publication);
    if (book == null) {
      throw const FormatException('Kavita original unavailable');
    }
    try {
      final details = await client.details(book, cancellation);
      cancellation.check();
      final stream = details.pageStream;
      if (!details.canReadOnline || stream == null) {
        throw const FormatException('Kavita original has no page stream');
      }
      return KavitaComicSession(
        details,
        client,
        cancellation,
        ComicDocument(
          publicationId: publication.id,
          initialPageIndex: (stream.lastRead ?? 0).clamp(
            0,
            stream.pageCount - 1,
          ),
          pages: [
            for (var i = 0; i < stream.pageCount; i++)
              ComicPageDescriptor(
                index: i,
                name: '${details.title} · ${i + 1}',
              ),
          ],
        ),
      );
    } catch (_) {
      cancellation.isCancelled = true;
      rethrow;
    }
  }
}

class KavitaComicSession implements ComicReaderSession {
  KavitaComicSession(this.book, this.client, this.cancellation, this.document);
  final CatalogBook book;
  final KavitaClient client;
  final MansouImportCancellation cancellation;
  @override
  final ComicDocument document;
  final _cache = <int, Future<Uint8List>>{};

  @override
  Future<Uint8List> readPage(int pageIndex) async {
    cancellation.check();
    RangeError.checkValidIndex(pageIndex, document.pages);
    final pending =
        _cache.remove(pageIndex) ??
        client.readPage(book, pageIndex, cancellation);
    _cache[pageIndex] = pending;
    while (_cache.length > 3) {
      _cache.remove(_cache.keys.first);
    }
    try {
      final bytes = await pending;
      cancellation.check();
      return bytes;
    } catch (_) {
      if (identical(_cache[pageIndex], pending)) _cache.remove(pageIndex);
      rethrow;
    }
  }

  @override
  Future<void> close() async {
    cancellation.isCancelled = true;
    _cache.clear();
  }
}
