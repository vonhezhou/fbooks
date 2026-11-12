import '../../support/source_catalog_fakes.dart';

import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_download_importer.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/mansou_fakes.dart';

void main() {
  test('search additions enrich a previously imported server task without duplicating its file or ID', () async {
    final publications = MemoryMansouPublications();
    addTearDown(publications.close);
    final server = LibrarySource(
      id: 'legacy-server',
      kind: LibrarySourceKind.mansou,
      name: 'Server',
      endpoint: Uri.parse('https://server.test/'),
    );
    const task = MansouDownload(
      id: 'legacy-task',
      title: 'Book',
      kind: MansouDownloadKind.novel,
    );
    final old = Publication(
      id: 'legacy-id',
      source: server,
      title: 'Book',
      format: PublicationFormat.epub,
      assets: [
        PublicationAsset(
          id: 'task',
          publicationId: 'legacy-id',
          kind: PublicationAssetKind.importedSource,
          location: task.identity(server),
        ),
        PublicationAsset(
          id: 'file',
          publicationId: 'legacy-id',
          kind: PublicationAssetKind.managedFile,
          location: Uri.file('/legacy.epub'),
        ),
      ],
    );
    await publications.save(old);
    final catalog = FakeSourceCatalog()..priorDownloads = [task];
    final book = CatalogBook(
      source: server,
      key: 'https://novel.test/book',
      sourceKey: 'source',
      title: 'Book',
      format: PublicationFormat.text,
    );
    final added = await CatalogLibrary(
      publications,
      catalog: catalog,
    ).add(book);
    expect(added.id, 'legacy-id');
    expect(added.format, PublicationFormat.epub);
    expect(
      added.assets.any((asset) => asset.location == Uri.file('/legacy.epub')),
      true,
    );
    expect(remoteBook(added)!.identity, book.identity);
    expect(publications.items, hasLength(1));
  });

  final source = LibrarySource(
    id: 'server',
    kind: LibrarySourceKind.mansou,
    name: 'Server',
    endpoint: Uri.parse('https://server.test/'),
  );
  final book = CatalogBook(
    source: source,
    sourceKey: 'novels',
    key: 'https://book.test/one',
    title: 'Book',
    format: PublicationFormat.text,
  );

  test('concurrent library additions share stable identity and preserve remote source', () async {
    final publications = MemoryMansouPublications();
    addTearDown(publications.close);
    final library = CatalogLibrary(publications);
    final result = await Future.wait([library.add(book), library.add(book)]);
    expect(result.first.id, result.last.id);
    expect(publications.items, hasLength(1));
    expect(remoteBook(result.first)!.key, book.key);
    expect(remoteBook(result.first)!.sourceKey, 'novels');
    final otherSource = LibrarySource(
      id: 'server-two',
      kind: LibrarySourceKind.mansou,
      name: 'Other',
      endpoint: source.endpoint,
    );
    final other = await library.add(
      CatalogBook(
        source: otherSource,
        sourceKey: 'novels',
        key: book.key,
        title: book.title,
        format: book.format,
      ),
    );
    expect(other.id, isNot(result.first.id));
  });

  test(
    'persisted server task resumes and transfer attaches to same publication',
    () async {
      final publications = MemoryMansouPublications();
      addTearDown(publications.close);
      final library = CatalogLibrary(publications);
      final original = await library.add(book);
      const task = MansouDownload(
        id: 'task',
        title: 'Book',
        kind: MansouDownloadKind.novel,
      );
      await library.attachDownload(book, task);
      expect(
        publications.items.single.assets.any(
          (asset) => asset.location == task.identity(source),
        ),
        true,
      );
      final assets = MemoryMansouAssets();
      final importer = MansouDownloadImporter(
        publications,
        FakeMansouClient(),
        MemoryMansouTokens(),
        assets,
        inspector: FakeMansouInspector(),
        covers: PublicationCoverStore(assets),
      );
      final acquired = await importer.acquire(
        source: source,
        download: task,
        format: PublicationFormat.epub,
        cancellation: MansouImportCancellation(),
      );
      expect(acquired.id, original.id);
      expect(remoteBook(acquired)!.identity, book.identity);
      expect(
        acquired.assets.any(
          (asset) => asset.kind == PublicationAssetKind.remoteContent,
        ),
        true,
      );
      expect(
        acquired.assets.any((asset) => asset.kind.isReadableLocalFile),
        true,
      );
      expect(publications.items, hasLength(1));
      expect(
        (await importer.acquire(
          source: source,
          download: task,
          format: PublicationFormat.epub,
          cancellation: MansouImportCancellation(),
        )).id,
        original.id,
      );
      expect(assets.files, hasLength(1));
    },
  );

  test(
    'failed local transfer preserves source metadata and server task for retry',
    () async {
      final publications = MemoryMansouPublications();
      addTearDown(publications.close);
      final library = CatalogLibrary(publications);
      const task = MansouDownload(
        id: 'task',
        title: 'Book',
        kind: MansouDownloadKind.novel,
      );
      await library.attachDownload(book, task);
      final original = publications.items.single;
      final assets = MemoryMansouAssets();
      final importer = MansouDownloadImporter(
        publications,
        FakeMansouClient(),
        MemoryMansouTokens(),
        assets,
        inspector: FakeMansouInspector(),
        covers: PublicationCoverStore(assets),
      );
      publications.failSave = true;
      await expectLater(
        importer.acquire(
          source: source,
          download: task,
          format: PublicationFormat.text,
          cancellation: MansouImportCancellation(),
        ),
        throwsStateError,
      );
      expect(publications.items.single, original);
      expect(assets.files, isEmpty);
    },
  );

  test(
    'adding a previously acquired OPDS result reuses library record',
    () async {
      final publications = MemoryMansouPublications();
      addTearDown(publications.close);
      final catalog = LibrarySource(
        id: 'opds',
        kind: LibrarySourceKind.opds,
        name: 'OPDS',
        endpoint: Uri.parse('https://catalog.test/'),
      );
      final href = Uri.parse('https://catalog.test/book.epub');
      final existing = Publication(
        id: 'old-id',
        source: catalog,
        title: 'Old',
        format: PublicationFormat.epub,
        assets: [
          PublicationAsset(
            id: 'remote',
            publicationId: 'old-id',
            kind: PublicationAssetKind.remoteAcquisition,
            location: href,
          ),
        ],
      );
      await publications.save(existing);
      final result = await CatalogLibrary(publications).add(
        CatalogBook(
          source: catalog,
          key: href.toString(),
          title: 'New',
          format: PublicationFormat.epub,
          acquisitions: [
            OpdsAcquisition(href: href, mediaType: 'application/epub+zip'),
          ],
        ),
      );
      expect(result.id, 'old-id');
      expect(publications.items, hasLength(1));
    },
  );
}
