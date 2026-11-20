import 'dart:typed_data';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/comic_document.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/data/sources/mansou_reading_sessions.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/mansou_fakes.dart';
import '../../support/source_catalog_fakes.dart';

class _UnusedComicFactory implements ComicReaderSessionFactory {
  @override
  Future<ComicReaderSession> open(Publication publication) =>
      throw StateError('Local reader should not be used');
}

class _UnusedFlowFactory implements FlowReadingSessionFactory {
  @override
  Future<FlowReadingSession> open(Publication publication) =>
      throw StateError('Local reader should not be used');
}

class _LocalComicFactory implements ComicReaderSessionFactory {
  @override
  Future<ComicReaderSession> open(Publication publication) async =>
      _LocalComicSession(publication.id);
}

class _LocalComicSession implements ComicReaderSession {
  _LocalComicSession(String id)
    : document = ComicDocument(
        publicationId: id,
        revision: 'local-revision',
        pages: [
          const ComicPageDescriptor(
            index: 0,
            name: 'First/1.jpg',
            fingerprint: 'first-fingerprint',
          ),
          const ComicPageDescriptor(
            index: 1,
            name: 'Second/1.jpg',
            fingerprint: 'second-fingerprint',
          ),
        ],
      );
  @override
  final ComicDocument document;
  @override
  Future<Uint8List> readPage(int index) async => Uint8List.fromList([index]);
  @override
  Future<void> close() async {}
}

class _LocalFlowFactory
    implements FlowReadingSessionFactory, CancellableFlowReadingSessionFactory {
  bool Function()? cancelled;
  @override
  Future<FlowReadingSession> openCancellable(
    Publication publication, {
    bool Function()? isCancelled,
  }) async {
    cancelled = isCancelled;
    if (isCancelled?.call() == true) throw const FlowConversionCancelled();
    return open(publication);
  }

  @override
  Future<FlowReadingSession> open(Publication publication) async =>
      _LocalFlowSession(publication.id);
}

class _LocalFlowSession implements FlowReadingSession {
  _LocalFlowSession(String id)
    : document = FlowDocument(
        publicationId: id,
        chapters: [
          const FlowChapter(
            index: 0,
            title: 'First',
            text: 'First body',
            blocks: [
              FlowBlock.text([FlowInline(text: 'First body')]),
            ],
          ),
          const FlowChapter(index: 1, title: 'Second', text: 'Second body'),
        ],
      );
  @override
  final FlowDocument document;
  @override
  Future<FlowChapter> loadChapter(int index) async => document.chapters[index];
  @override
  Future<void> close() async {}
}

void main() {
  test('local source forwards the live cancellation callback', () async {
    final local = _LocalFlowFactory();
    final cancellation = MansouImportCancellation();
    final session = await SourceFlowSessionFactory(local, FakeSourceCatalog())
        .open(
          const Publication(
            id: 'local',
            title: 'Local',
            format: PublicationFormat.text,
            source: LibrarySource(
              id: 'local',
              kind: LibrarySourceKind.local,
              name: 'Local',
            ),
          ),
          cancellation: cancellation,
        );
    expect(local.cancelled!(), isFalse);
    cancellation.isCancelled = true;
    expect(local.cancelled!(), isTrue);
    await session.close();
  });
  final source = LibrarySource(
    id: 'server',
    kind: LibrarySourceKind.mansou,
    name: 'Server',
    endpoint: Uri.parse('https://server.test/'),
  );
  final chapters = [
    const CatalogChapter(key: 'second', title: 'Second'),
    const CatalogChapter(key: 'first', title: 'First'),
  ];

  test('downloaded comic maps archive folders back to stable chapter/page positions without network', () async {
    final publications = MemoryMansouPublications();
    addTearDown(publications.close);
    final library = CatalogLibrary(publications);
    final book = CatalogBook(
      source: source,
      key: 'work',
      sourceKey: 'comic',
      title: 'Comic',
      format: PublicationFormat.comicArchive,
      chapters: chapters,
    );
    const task = MansouDownload(
      id: 'task',
      title: 'Comic',
      kind: MansouDownloadKind.comic,
    );
    await library.attachDownload(book, task);
    final saved = publications.items.single;
    final local = Publication(
      id: saved.id,
      source: source,
      title: saved.title,
      format: saved.format,
      assets: [
        ...saved.assets,
        PublicationAsset(
          id: 'local',
          publicationId: saved.id,
          kind: PublicationAssetKind.managedFile,
          location: Uri.file('/book.cbz'),
        ),
      ],
    );
    final httpClient = MockClient((_) => throw StateError('Offline'));
    addTearDown(httpClient.close);
    final session = await SourceComicSessionFactory(
      _LocalComicFactory(),
      FakeSourceCatalog(),
      HttpMansouCatalog(httpClient, MemoryMansouTokens()),
      MemorySourceProgress(),
    ).open(local);
    expect(session.document.revision, 'local-revision');
    expect(session.document.pages.first.fingerprint, 'first-fingerprint');
    expect(session.document.pages.last.fingerprint, 'second-fingerprint');
    expect(session.document.pages.first.chapterId, 'first');
    expect(session.document.pages.first.chapterPageIndex, 0);
    expect(session.document.pages.last.chapterId, 'second');
    expect(await session.readPage(1), [1]);
    await session.close();
  });

  test(
    'downloaded EPUB preserves chapter URLs across offline reordering',
    () async {
      final publications = MemoryMansouPublications();
      addTearDown(publications.close);
      final library = CatalogLibrary(publications);
      final book = CatalogBook(
        source: source,
        key: 'work',
        sourceKey: 'novel',
        title: 'Novel',
        format: PublicationFormat.text,
        chapters: chapters,
      );
      const task = MansouDownload(
        id: 'task',
        title: 'Novel',
        kind: MansouDownloadKind.novel,
      );
      await library.attachDownload(book, task);
      final saved = publications.items.single;
      final local = Publication(
        id: saved.id,
        source: source,
        title: saved.title,
        format: PublicationFormat.epub,
        assets: [
          ...saved.assets,
          PublicationAsset(
            id: 'local',
            publicationId: saved.id,
            kind: PublicationAssetKind.managedFile,
            location: Uri.file('/book.epub'),
          ),
        ],
      );
      final session = await SourceFlowSessionFactory(
        _LocalFlowFactory(),
        FakeSourceCatalog(),
      ).open(local);
      expect(session.document.chapters.first.sourceKey, 'first');
      expect((await session.loadChapter(0)).blocks, isNotEmpty);
      expect((await session.loadChapter(1)).sourceKey, 'second');
      expect((await session.loadChapter(1)).text, 'Second body');
      expect(remoteBook(local)!.identity, book.identity);
      await session.close();
    },
  );

  test('comic reopens chapter by stable ID after directory order changes and loads images lazily', () async {
    final publications = MemoryMansouPublications();
    addTearDown(publications.close);
    final book = CatalogBook(
      source: source,
      sourceKey: 'comic',
      key: 'work',
      title: 'Comic',
      format: PublicationFormat.comicArchive,
      chapters: chapters,
    );
    final publication = await CatalogLibrary(publications).add(book);
    final progress = MemorySourceProgress();
    await progress.save(
      ReadingProgress(
        publicationId: publication.id,
        locator: const ComicPageLocator(1, chapterId: 'first'),
        updatedAt: DateTime.now(),
      ),
    );
    final catalog = FakeSourceCatalog()..onDetails = (_) async => book;
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      expect(request.url.path, '/api/v1/image');
      expect(request.url.queryParameters['episodeId'], 'first');
      expect(request.headers['Authorization'], 'Bearer token');
      return http.Response.bytes([1, 2, 3], 200);
    });
    addTearDown(client.close);
    final session = await SourceComicSessionFactory(
      _UnusedComicFactory(),
      catalog,
      HttpMansouCatalog(
        client,
        MemoryMansouTokens()..values['server'] = 'token',
      ),
      progress,
    ).open(publication);
    expect(session.document.chapterId, 'first');
    expect(requests, 0);
    expect(await session.readPage(1), [1, 2, 3]);
    await session.readPage(1);
    expect(requests, 1);
    await session.close();
  });

  test(
    'novel chapters load on demand, reuse cache and retain source chapter URL',
    () async {
      final publications = MemoryMansouPublications();
      addTearDown(publications.close);
      final book = CatalogBook(
        source: source,
        sourceKey: 'novel',
        key: 'book',
        title: 'Novel',
        format: PublicationFormat.text,
        chapters: chapters,
      );
      final publication = await CatalogLibrary(publications).add(book);
      final catalog = FakeSourceCatalog()..onDetails = (_) async => book;
      final session = await SourceFlowSessionFactory(
        _UnusedFlowFactory(),
        catalog,
      ).open(publication);
      expect(catalog.chapterLoads, 0);
      expect(session.document.chapters.last.sourceKey, 'first');
      expect((await session.loadChapter(1)).text, contains('第一段'));
      await session.loadChapter(1);
      expect(catalog.chapterLoads, 1);
      await session.close();
    },
  );

  test('chapter locators round-trip without affecting legacy encodings', () {
    for (final original in [
      const ComicPageLocator(3, chapterId: 'a/b:1'),
      const TextOffsetLocator(
        chapterIndex: 2,
        offset: 44,
        paragraphIndex: 3,
        characterOffset: 4,
        chapterId: 'https://novel.test/ch/3',
      ),
    ]) {
      final encoded = ReadingLocatorCodec.encode(original);
      final decoded = ReadingLocatorCodec.decode(
        type: encoded.type,
        value: encoded.value,
      );
      if (decoded is ComicPageLocator) expect(decoded.chapterId, 'a/b:1');
      if (decoded is TextOffsetLocator) {
        expect(decoded.chapterId, 'https://novel.test/ch/3');
        expect(decoded.characterOffset, 4);
      }
    }
    expect(ReadingLocatorCodec.encode(const ComicPageLocator(3)).value, '3');
    expect(
      ReadingLocatorCodec.encode(
        const TextOffsetLocator(chapterIndex: 2, offset: 44),
      ).value,
      '2:44',
    );
  });
}
