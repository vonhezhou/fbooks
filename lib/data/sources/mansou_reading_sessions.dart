import 'dart:typed_data';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/comic_document.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';

class SourceComicSessionFactory
    implements CancellableComicReaderSessionFactory {
  SourceComicSessionFactory(
    this._local,
    this._catalog,
    this._images,
    this._progress,
  );
  final ComicReaderSessionFactory _local;
  final SourceCatalog _catalog;
  final HttpMansouCatalog _images;
  final ReadingProgressRepository _progress;

  @override
  Future<ComicReaderSession> open(
    Publication publication, {
    MansouImportCancellation? cancellation,
  }) async {
    final book = remoteBook(publication);
    if (book == null) return _local.open(publication);
    if (publication.assets.any((asset) => asset.kind.isReadableLocalFile)) {
      final local = await _local.open(publication);
      return book.chapters.isEmpty
          ? local
          : _OfflineComicSession(local, book.chapters);
    }
    cancellation ??= MansouImportCancellation();
    try {
      final details = await _catalog.details(book, cancellation);
      if (details.chapters.isEmpty) {
        throw const FormatException('No readable chapters');
      }
      final locator = (await _progress.load(publication.id))?.locator;
      final key = locator is ComicPageLocator ? locator.chapterId : null;
      final chapter =
          details.chapters.where((chapter) => chapter.key == key).firstOrNull ??
          details.chapters.first;
      final pages = await _catalog.pages(book, chapter.key, cancellation);
      return MansouComicSession(
        book: book,
        images: _images,
        cancellation: cancellation,
        keys: pages,
        document: ComicDocument(
          publicationId: publication.id,
          chapterId: chapter.key,
          chapters: [
            for (final item in details.chapters)
              ComicChapterDescriptor(id: item.key, title: item.title),
          ],
          pages: [
            for (var i = 0; i < pages.length; i++)
              ComicPageDescriptor(
                index: i,
                name: '${chapter.title} · ${i + 1}',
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

class MansouComicSession implements ComicReaderSession {
  MansouComicSession({
    required this.book,
    required this.images,
    required this.cancellation,
    required this.keys,
    required this.document,
  });
  final CatalogBook book;
  final HttpMansouCatalog images;
  final MansouImportCancellation cancellation;
  final List<String> keys;
  @override
  final ComicDocument document;
  final _cache = <int, Future<Uint8List>>{};

  @override
  Future<Uint8List> readPage(int pageIndex) async {
    cancellation.check();
    final cached = _cache.remove(pageIndex);
    final future =
        cached ??
        images.image(book, document.chapterId!, keys[pageIndex], cancellation);
    _cache[pageIndex] = future;
    while (_cache.length > 3) {
      _cache.remove(_cache.keys.first);
    }
    try {
      return await future;
    } catch (_) {
      if (identical(_cache[pageIndex], future)) _cache.remove(pageIndex);
      rethrow;
    }
  }

  @override
  Future<void> close() async {
    cancellation.isCancelled = true;
    _cache.clear();
  }
}

class SourceFlowSessionFactory implements FlowReadingSessionFactory {
  SourceFlowSessionFactory(this._local, this._catalog);
  final FlowReadingSessionFactory _local;
  final SourceCatalog _catalog;

  @override
  Future<FlowReadingSession> open(
    Publication publication, {
    MansouImportCancellation? cancellation,
  }) async {
    final book = remoteBook(publication);
    Future<FlowReadingSession> openLocal() {
      final local = _local;
      return local is CancellableFlowReadingSessionFactory
          ? (local as CancellableFlowReadingSessionFactory).openCancellable(
              publication,
              isCancelled: () => cancellation?.isCancelled ?? false,
            )
          : local.open(publication);
    }
    cancellation?.check();
    if (book == null) return openLocal();
    if (publication.assets.any((asset) => asset.kind.isReadableLocalFile)) {
      final local = await openLocal();
      return book.chapters.isEmpty
          ? local
          : _OfflineFlowSession(local, book.chapters);
    }
    cancellation ??= MansouImportCancellation();
    try {
      final details = await _catalog.details(book, cancellation);
      if (details.chapters.isEmpty) {
        throw const FormatException('No readable chapters');
      }
      return MansouFlowSession(
        book,
        _catalog,
        cancellation,
        FlowDocument(
          publicationId: publication.id,
          chapters: [
            for (var i = 0; i < details.chapters.length; i++)
              FlowChapter(
                index: i,
                title: details.chapters[i].title,
                text: '',
                sourceKey: details.chapters[i].key,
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

class MansouFlowSession implements FlowReadingSession {
  MansouFlowSession(this.book, this.catalog, this.cancellation, this.document);
  final CatalogBook book;
  final SourceCatalog catalog;
  final MansouImportCancellation cancellation;
  @override
  final FlowDocument document;
  final _cache = <int, Future<FlowChapter>>{};

  @override
  Future<FlowChapter> loadChapter(int index) async {
    cancellation.check();
    final cached = _cache.remove(index);
    final chapter = document.chapters[index];
    final future =
        cached ??
        catalog
            .text(book, chapter.sourceKey!, cancellation)
            .then(
              (text) => FlowChapter(
                index: index,
                title: chapter.title,
                text: text,
                sourceKey: chapter.sourceKey,
              ),
            );
    _cache[index] = future;
    while (_cache.length > 3) {
      _cache.remove(_cache.keys.first);
    }
    try {
      return await future;
    } catch (_) {
      if (identical(_cache[index], future)) _cache.remove(index);
      rethrow;
    }
  }

  @override
  Future<void> close() async {
    cancellation.isCancelled = true;
    _cache.clear();
  }
}

class _OfflineComicSession implements ComicReaderSession {
  _OfflineComicSession(this._local, List<CatalogChapter> chapters) {
    final folders = <String, List<CatalogChapter>>{};
    for (final chapter in chapters) {
      final folder = (chapter.key == '_default' ? '_default' : chapter.title)
          .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      folders.putIfAbsent(folder, () => []).add(chapter);
    }
    final counts = <String, int>{};
    final pages = <ComicPageDescriptor>[];
    for (final page in _local.document.pages) {
      final folder = page.name.split('/').first;
      final matches = folders[folder];
      final chapter = matches?.length == 1 ? matches!.single : null;
      final pageIndex = chapter == null
          ? null
          : counts.update(chapter.key, (value) => value + 1, ifAbsent: () => 0);
      pages.add(
        ComicPageDescriptor(
          index: page.index,
          name: page.name,
          chapterId: chapter?.key,
          chapterPageIndex: pageIndex,
          fingerprint: page.fingerprint,
        ),
      );
    }
    document = ComicDocument(
      publicationId: _local.document.publicationId,
      revision: _local.document.revision,
      pages: pages,
    );
  }
  final ComicReaderSession _local;
  @override
  late final ComicDocument document;
  @override
  Future<Uint8List> readPage(int pageIndex) => _local.readPage(pageIndex);
  @override
  Future<void> close() => _local.close();
}

class _OfflineFlowSession
    implements FlowReadingSession, FlowCompatibilityReadingSession {
  _OfflineFlowSession(this._local, this._chapters) {
    document = FlowDocument(
      publicationId: _local.document.publicationId,
      tableOfContents: _local.document.tableOfContents,
      pageDirection: _local.document.pageDirection,
      chapters: [for (final chapter in _local.document.chapters) _map(chapter)],
    );
  }
  final FlowReadingSession _local;
  final List<CatalogChapter> _chapters;
  @override
  FlowCompatibilityReason? get compatibilityReason {
    final local = _local;
    return local is FlowCompatibilityReadingSession
        ? (local as FlowCompatibilityReadingSession).compatibilityReason
        : null;
  }
  @override
  late final FlowDocument document;
  FlowChapter _map(FlowChapter chapter) {
    final match = _chapters
        .where((item) => item.title == chapter.title)
        .toList();
    final key = match.length == 1
        ? match.single.key
        : _chapters.length == _local.document.chapters.length
        ? _chapters[chapter.index].key
        : null;
    return FlowChapter(
      index: chapter.index,
      title: chapter.title,
      text: chapter.text,
      inlines: chapter.inlines,
      blocks: chapter.blocks,
      embeddedFonts: chapter.embeddedFonts,
      layoutFeatures: chapter.layoutFeatures,
      transitionalHtml: chapter.transitionalHtml,
      estimatedCharacterCount: chapter.estimatedCharacterCount,
      sourceKey: key,
    );
  }

  @override
  Future<FlowChapter> loadChapter(int index) async =>
      _map(await _local.loadChapter(index));
  @override
  Future<void> close() => _local.close();
}
