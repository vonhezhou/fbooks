import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/data/reader/mobi_parser.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:unseal/mobi.dart' as mobi;

class MobiFlowBook extends HtmlFlowBook {
  MobiFlowBook(Uint8List bytes) : this._(parseMobiForFlow(bytes));
  MobiFlowBook._(mobi.MobiBook book)
    : isKf8 = book.format == mobi.BookFormat.azw3,
      super(
        formatKey: 'mobi',
        files: [
          for (final file in book.files.html) MapEntry(file.path, file.content),
        ],
        styles: {
          for (final file in book.files.css)
            normalizeEpubPath(file.path): file.content,
        },
        resources: {
          for (final file in [...book.files.images, ...book.files.fonts])
            normalizeEpubPath(file.path): (
              bytes: file.content,
              mimeType: file.type,
            ),
        },
        inspection: _inspection(book),
        navigation: [
          for (final point in _navigation(book.navigation.navPoints))
            (title: point.label, reference: point.content),
        ],
      );
  final bool isKf8;

  static Future<MobiFlowBook> open(String filePath) async =>
      MobiFlowBook(await File(filePath).readAsBytes());
}

PublicationInspection _inspection(mobi.MobiBook book) {
  final metadata = book.metadata;
  final cover = metadata.cover;
  return PublicationInspection(
    metadata: PublicationMetadataPatch(
      title: metadata.title?.trim().isEmpty == true ? null : metadata.title,
      authors: metadata.authors.isEmpty ? null : metadata.authors,
      description: metadata.description,
      publishedAt: metadata.publishedAt,
      tags: metadata.subjects.isEmpty ? null : metadata.subjects,
    ),
    cover: cover == null || cover.bytes.isEmpty
        ? null
        : CoverPayload(
            fileName: 'cover.${cover.fileExtension}',
            bytes: cover.bytes,
            mediaType: cover.mimeType,
          ),
  );
}

Iterable<mobi.NavPoint> _navigation(Iterable<mobi.NavPoint> points) sync* {
  for (final point in points) {
    yield point;
    yield* _navigation(point.subNavPoints);
  }
}
