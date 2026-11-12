import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fbooks/data/reader/archive_comic_reader_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/application/reader/comic_position_resolver.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fingerprints detect middle-byte edits and recover renamed pages after insertion', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-cbz-fingerprint-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/book.cbz');
    final publication = Publication(
      id: 'book',
      title: 'Book',
      format: PublicationFormat.comicArchive,
      source: const LibrarySource(
        id: 'local',
        kind: LibrarySourceKind.local,
        name: 'Local',
      ),
      assets: [
        PublicationAsset(
          id: 'asset',
          publicationId: 'book',
          kind: PublicationAssetKind.localFile,
          location: file.uri,
        ),
      ],
    );
    final factory = ArchiveComicReaderSessionFactory(
      _MemoryEncodingRepository(),
    );
    Future<void> write(Map<String, List<int>> files) async {
      final archive = Archive();
      for (final entry in files.entries) {
        archive.addFile(
          ArchiveFile(entry.key, entry.value.length, entry.value),
        );
      }
      await file.writeAsBytes(ZipEncoder().encode(archive));
    }

    final originalBytes = List<int>.filled(200000, 1);
    await write({
      '1.png': [1],
      '2.png': originalBytes,
    });
    final original = await factory.open(publication);
    final old = ComicPageLocator(
      1,
      documentRevision: original.document.revision,
      pageFingerprint: original.document.pages[1].fingerprint,
    );
    expect(old.pageFingerprint, startsWith('zip-crc32-v1:'));
    await original.close();
    await write({
      '1.png': [1],
      '2.png': [...originalBytes]..[100000] = 2,
    });
    final edited = await factory.open(publication);
    expect(edited.document.revision, isNot(old.documentRevision));
    expect(resolveComicPosition(edited.document, old), isNull);
    await edited.close();
    await write({
      '0.png': [0],
      '1.png': [1],
      'renamed.png': originalBytes,
    });
    final reordered = await factory.open(publication);
    expect(resolveComicPosition(reordered.document, old), 2);
    expect(await reordered.readPage(2), originalBytes);
    await reordered.close();
    await write({
      '0.png': [0],
      'copy.png': originalBytes,
      'renamed.png': originalBytes,
    });
    final duplicate = await factory.open(publication);
    expect(resolveComicPosition(duplicate.document, old), isNull);
    await duplicate.close();
  });

  test('opens a CBZ and reads naturally ordered image pages', () async {
    final directory = await Directory.systemTemp.createTemp('fbooks-cbz-test-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/sample.cbz');

    final archive = Archive()
      ..addFile(ArchiveFile('chapter/10.jpg', 1, [10]))
      ..addFile(ArchiveFile('chapter/2.jpg', 1, [2]))
      ..addFile(ArchiveFile('chapter/1.jpg', 1, [1]));
    await file.writeAsBytes(ZipEncoder().encode(archive));

    final publication = Publication(
      id: 'sample',
      source: const LibrarySource(
        id: 'local-library',
        kind: LibrarySourceKind.local,
        name: 'Local library',
      ),
      title: 'Sample',
      format: PublicationFormat.comicArchive,
      assets: [
        PublicationAsset(
          id: 'sample-file',
          publicationId: 'sample',
          kind: PublicationAssetKind.localFile,
          location: Uri.file(file.path),
        ),
      ],
    );

    final session = await ArchiveComicReaderSessionFactory(
      _MemoryEncodingRepository(),
    ).open(publication);

    expect(session.document.pages.map((page) => page.name), [
      'chapter/1.jpg',
      'chapter/2.jpg',
      'chapter/10.jpg',
    ]);
    expect(await session.readPage(1), [2]);
    await session.close();
  });
}

class _MemoryEncodingRepository
    implements ComicArchiveFileNameEncodingRepository {
  @override
  Future<void> delete(PublicationId publicationId) async {}

  @override
  Future<String?> load(PublicationId publicationId) async => null;

  @override
  Future<void> save(PublicationId publicationId, String? encodingName) async {}
}
