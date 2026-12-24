import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/epub_media_format.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/data/reader/mobi_parser.dart';
import 'package:html/dom.dart' as dom;
import 'package:unseal/mobi.dart' as mobi;

class MobiFlowBook extends HtmlFlowBook {
  MobiFlowBook(Uint8List bytes) : this._(parseMobiForFlow(bytes));
  MobiFlowBook._(mobi.MobiBook book)
    : isKf8 = book.format == mobi.BookFormat.azw3,
      _records = {
        if (book.format == mobi.BookFormat.azw3)
          for (final file in book.files.others) file.name: file,
      },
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

  final Map<String, mobi.BinaryFile> _records;
  final _chapterMedia =
      <int, List<({EpubMediaItem item, List<OriginalResource> sources})>>{};
  static final _embed = RegExp(
    r'^kindle:embed:([0-9a-v]{1,8})(?:\?mime=([a-z0-9.+-]+/[a-z0-9.+-]+))?$',
    caseSensitive: false,
  );

  @override
  bool get inlineImages => isKf8;

  @override
  bool prepareMedia(dom.Document document, int index) {
    if (!isKf8) return false;
    final nodes = indexFlowMedia(document);
    if (nodes.isEmpty) return false;
    _chapterMedia.putIfAbsent(index, () => nodes.map(_resolveMedia).toList());
    return true;
  }

  ({EpubMediaItem item, List<OriginalResource> sources}) _resolveMedia(
    dom.Element node,
  ) {
    final video = node.localName == 'video';
    final sources = <String, OriginalResource>{};
    for (final element in [
      node,
      ...node.children.where((e) => e.localName == 'source'),
    ]) {
      final ref = _embed.firstMatch(element.attributes['src']?.trim() ?? '');
      if (ref == null) continue;
      final key = int.parse(ref[1]!, radix: 32).toRadixString(32);
      final record = _records[key];
      if (record == null ||
          record.type != node.localName ||
          record.content.length > EpubFlowConverter.maxEntryBytes) {
        continue;
      }
      final declared = ref[2] ?? element.attributes['type']?.split(';').first;
      final mime =
          declared?.trim().toLowerCase() ??
          inferFlowMediaType(record.content, video: video);
      if (mime == null ||
          !mime.startsWith('${record.type}/') ||
          !matchesEpubMedia(mime, record.content)) {
        continue;
      }
      sources[key] = (mimeType: mime, bytes: record.content);
    }
    return (
      item: (
        video: video,
        label: (node.attributes['title'] ?? node.attributes['aria-label'] ?? '')
            .trim(),
        sourceCount: sources.length,
      ),
      sources: sources.values.toList(growable: false),
    );
  }

  List<EpubMediaItem> chapterMedia(int chapter) => [
    for (final entry in _chapterMedia[chapter] ?? const []) entry.item,
  ];

  OriginalResource? readMedia(int chapter, int index, int candidate) {
    final entries = _chapterMedia[chapter];
    if (entries == null || index < 0 || index >= entries.length) return null;
    final sources = entries[index].sources;
    if (candidate < 0 || candidate >= sources.length) return null;
    final data = sources[candidate];
    // 只跨 isolate 传递所选媒体，避免视图连同整本 PDB 一起复制。
    return (mimeType: data.mimeType, bytes: Uint8List.fromList(data.bytes));
  }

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
