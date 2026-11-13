import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/mobi_parser.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:html/parser.dart' as html;
import 'package:unseal/mobi.dart' as mobi;

/// 保留整书容器解析结果，仅按需生成受控章节。由后台 isolate 持有。
class MobiFlowBook {
  MobiFlowBook(Uint8List bytes) : _book = parseMobiForFlow(bytes) {
    if (_book.header.encryptionType != 0) {
      throw const FormatException('Encrypted MOBI is unsupported');
    }
    if (_book.files.html.isEmpty) {
      throw const FormatException('MOBI contains no readable content');
    }
    for (final (index, file) in _book.files.html.indexed) {
      final key = normalizeEpubPath(file.path);
      if (_chapterPaths.containsKey(key)) {
        throw const FormatException('MOBI contains duplicate content paths');
      }
      _chapterPaths[key] = index;
    }
    for (final point in _navigation(_book.navigation.navPoints)) {
      final target = link(_book.files.html.first.path, point.content);
      if (target != null) {
        _contents.add(
          FlowTableOfContentsEntry(
            title: point.label,
            chapterIndex: target.chapterIndex,
            anchor: target.anchor,
          ),
        );
      }
    }
  }

  static Future<MobiFlowBook> open(String filePath) async =>
      MobiFlowBook(await File(filePath).readAsBytes());

  final mobi.MobiBook _book;
  final _chapterPaths = <String, int>{};
  final _contents = <FlowTableOfContentsEntry>[];
  late final _resources = {
    for (final file in [..._book.files.images, ..._book.files.fonts])
      normalizeEpubPath(file.path): file,
  };

  PublicationInspection get inspection {
    final metadata = _book.metadata;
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

  FlowDocument document(String publicationId) => FlowDocument(
    publicationId: publicationId,
    chapters: [
      for (final (index, file) in _book.files.html.indexed)
        FlowChapter(
          index: index,
          title: _title(index),
          text: '',
          sourceKey: _key(index),
          estimatedCharacterCount: file.content.length ~/ 2,
        ),
    ],
    tableOfContents: List.unmodifiable(_contents),
  );

  String _key(int index) =>
      'mobi:${normalizeEpubPath(_book.files.html[index].path)}';

  String _title(int index) =>
      _contents
          .where((entry) => entry.chapterIndex == index)
          .firstOrNull
          ?.title ??
      'Chapter ${index + 1}';

  FlowLinkTarget? link(String source, String reference) {
    final uri = Uri.tryParse(reference);
    final targetPath = resolveEpubPath(source, reference);
    final index = _chapterPaths[targetPath];
    if (uri == null || index == null) return null;
    return FlowLinkTarget(
      chapterIndex: index,
      anchor: uri.fragment.isEmpty ? null : uri.fragment,
    );
  }

  Future<(FlowHtmlContent, List<FlowEmbeddedFont>)> _content(
    int index, {
    required bool resources,
  }) async {
    final file = _book.files.html[index];
    final document = html.parse(file.content);
    // 样式可能影响正文空白，搜索与阅读均执行同一 CSS 转换。
    final fonts = await _styles(resources: resources)
        .resolve(document, file.path);
    final content = parseFlowHtml(
      document.outerHtml,
      resolveLink: (reference) => link(file.path, reference),
      resolveImage: resources
          ? (reference) {
              final target = resolveEpubPath(file.path, reference);
              return _resource(target)?.content;
            }
          : null,
    );
    return (content, fonts);
  }

  mobi.BinaryFile? _resource(String? target) => _resources[target];

  EpubStyleResolver _styles({required bool resources}) => EpubStyleResolver(
    readCss: (target) async => _book.files.css
        .where((file) => normalizeEpubPath(file.path) == target)
        .firstOrNull
        ?.content,
    readResource: (target) async {
      if (!resources) return null;
      final file = _resource(target);
      return file == null ? null : (bytes: file.content, mimeType: file.type);
    },
  );

  Future<FlowChapter> chapter(int index, {bool textOnly = false}) async {
    final (content, fonts) = await _content(index, resources: !textOnly);
    return FlowChapter(
      index: index,
      title: _title(index),
      sourceKey: _key(index),
      text: content.text,
      blocks: textOnly ? const [] : content.blocks,
      embeddedFonts: fonts,
    );
  }

  Future<FlowLinkContent?> linkContent(FlowLinkTarget target) async {
    if (target.chapterIndex < 0 ||
        target.chapterIndex >= _book.files.html.length) {
      return null;
    }
    final (content, _) = await _content(target.chapterIndex, resources: false);
    var offset = 0;
    if (target.anchor case final anchor? when anchor.isNotEmpty) {
      final positions = content.anchors[anchor];
      if (positions == null || positions.length != 1) return null;
      offset = positions.single;
    }
    final index = FlowTextIndex(
      FlowChapter(
        index: target.chapterIndex,
        title: '',
        text: content.text,
        sourceKey: _key(target.chapterIndex),
      ),
    );
    return FlowLinkContent(
      locator: TextOffsetLocator(
        chapterIndex: target.chapterIndex,
        offset: 0,
        chapterId: index.chapterKey,
        textRange: index.range(offset, offset),
      ),
    );
  }
}

Iterable<mobi.NavPoint> _navigation(Iterable<mobi.NavPoint> points) sync* {
  for (final point in points) {
    yield point;
    yield* _navigation(point.subNavPoints);
  }
}
