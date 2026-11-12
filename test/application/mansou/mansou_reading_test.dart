import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_download_importer.dart';
import 'package:fbooks/data/mansou/http_mansou_client.dart';
import 'package:fbooks/data/reader/archive_comic_reader_session.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/mansou_fakes.dart';

void main() {
  for (final format in [
    PublicationFormat.comicArchive,
    PublicationFormat.epub,
    PublicationFormat.text,
  ]) {
    test(
      'exported $format opens through the existing reader session factory',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'fbooks-mansou-reading-',
        );
        addTearDown(() => directory.delete(recursive: true));
        final publications = MemoryMansouPublications();
        addTearDown(publications.close);
        final assets = _TemporaryAssets(directory);
        final image = base64Decode(
          'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7',
        );
        final archive = Archive();
        if (format == PublicationFormat.comicArchive) {
          archive.addFile(ArchiveFile('1.gif', image.length, image));
        } else if (format == PublicationFormat.epub) {
          final files = {
            'mimetype': 'application/epub+zip',
            'META-INF/container.xml': '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/book.opf" /></rootfiles></container>',
            'OEBPS/book.opf': '<package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Novel</dc:title></metadata><manifest><item id="chapter" href="chapter.xhtml" media-type="application/xhtml+xml"/><item id="nav" href="toc.ncx" media-type="application/x-dtbncx+xml"/></manifest><spine toc="nav"><itemref idref="chapter"/></spine></package>',
            'OEBPS/toc.ncx': '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>Novel</text></docTitle><navMap><navPoint id="chapter" playOrder="1"><navLabel><text>Chapter</text></navLabel><content src="chapter.xhtml"/></navPoint></navMap></ncx>',
            'OEBPS/chapter.xhtml':
                '<html><body><p>Hello from Mansou.</p></body></html>',
          };
          for (final entry in files.entries) {
            final bytes = utf8.encode(entry.value);
            archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
          }
        }
        final bytes = format == PublicationFormat.text
            ? utf8.encode('Hello from Mansou.')
            : ZipEncoder().encode(archive);
        final client = HttpMansouClient(
          MockClient(
            (request) async => request.method == 'POST'
                ? http.Response('{}', 200)
                : http.Response.bytes(bytes, 200),
          ),
        );
        final importer = MansouDownloadImporter(
          publications,
          client,
          MemoryMansouTokens(),
          assets,
          inspector: FakeMansouInspector(),
          covers: PublicationCoverStore(assets),
        );
        final source = LibrarySource(
          id: 'server',
          kind: LibrarySourceKind.mansou,
          name: 'Mansou',
          endpoint: Uri.parse('https://server.example/'),
        );
        final publication = await importer.acquire(
          source: source,
          download: MansouDownload(
            id: 'task',
            title: 'Book',
            kind: format == PublicationFormat.comicArchive
                ? MansouDownloadKind.comic
                : MansouDownloadKind.novel,
          ),
          format: format,
          cancellation: MansouImportCancellation(),
        );
        if (format == PublicationFormat.comicArchive) {
          final session = await ArchiveComicReaderSessionFactory(_Encoding())
              .open(publication);
          addTearDown(session.close);
          expect(session.document.pages, hasLength(1));
          expect(await session.readPage(0), image);
        } else {
          final session = await LocalFlowReadingSessionFactory().open(
            publication,
          );
          addTearDown(session.close);
          final chapter = await session.loadChapter(0);
          expect(chapter.text, contains('Hello from Mansou.'));
        }
      },
    );
  }
}

class _TemporaryAssets implements ManagedAssetStore {
  _TemporaryAssets(this.directory);
  final Directory directory;

  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final file = File('${directory.path}/$assetId.$fileName');
    await file.writeAsBytes(await bytes.expand((chunk) => chunk).toList());
    return file.uri;
  }

  @override
  Future<void> delete(Uri location) => File.fromUri(location).delete();
}

class _Encoding implements ComicArchiveFileNameEncodingRepository {
  @override
  Future<String?> load(String publicationId) async => null;
  @override
  Future<void> save(String publicationId, String? encodingName) async {}
  @override
  Future<void> delete(String publicationId) async {}
}
