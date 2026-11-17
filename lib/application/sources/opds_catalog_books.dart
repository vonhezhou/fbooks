import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';

PublicationFormat? acquisitionFormat(OpdsAcquisition acquisition) =>
    switch (acquisition.mediaType?.split(';').first.trim().toLowerCase()) {
      'audio/mpeg' ||
      'audio/mp4' ||
      'audio/x-m4a' ||
      'audio/x-m4b' ||
      'audio/m4b' => PublicationFormat.audio,
      'application/epub+zip' => PublicationFormat.epub,
      'text/markdown' => PublicationFormat.markdown,
      'text/html' => PublicationFormat.html,
      'application/x-fictionbook+xml' ||
      'application/fb2+zip' ||
      'application/x-zip-compressed-fb2' => PublicationFormat.fb2,
      'application/x-mobipocket-ebook' ||
      'application/vnd.amazon.mobi8-ebook' => PublicationFormat.mobi,
      'application/pdf' => PublicationFormat.pdf,
      'application/vnd.comicbook+zip' ||
      'application/x-cbz' => PublicationFormat.comicArchive,
      'text/plain' => PublicationFormat.text,
      _ => PublicationFormatDetector.fromFileName(acquisition.href.path),
    };

List<CatalogBook> catalogBooks(LibrarySource source, OpdsCatalog catalog) => [
  for (final book in catalog.publications)
    if (book.acquisitions
        .where((item) => acquisitionFormat(item) != null)
        .isNotEmpty)
      CatalogBook(
        source: source,
        key: book.acquisitions
            .firstWhere((item) => acquisitionFormat(item) != null)
            .href
            .toString(),
        title: book.title,
        authors: book.authors,
        format: acquisitionFormat(
          book.acquisitions.firstWhere(
            (item) => acquisitionFormat(item) != null,
          ),
        )!,
        cover: book.coverUri,
        description: book.description,
        publishedAt: book.publishedAt,
        tags: book.tags,
        acquisitions: book.acquisitions
            .where((item) => acquisitionFormat(item) != null)
            .toList(),
      ),
];
