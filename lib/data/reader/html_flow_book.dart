import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/local_svg_image.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:html/parser.dart' as html;
import 'package:html/dom.dart' as dom;
import 'package:logging/logging.dart';

final _conversionLogger = Logger('reader.conversion');

/// 包内容经格式适配器解析后，共用语义转换、目录、搜索与链接坐标。
class HtmlFlowBook {
  HtmlFlowBook({
    required this.formatKey,
    required List<MapEntry<String, String>> files,
    required this.inspection,
    this.readMarkup,
    this.readResource,
    this.readCss,
    this.markupLengths = const {},
    this.resources = const {},
    this.styles = const {},
    this.resolvePath = resolveEpubPath,
    this.preserveBlockStyles = false,
    this.listMarkerMode = FlowListMarkerMode.text,
    this.pageDirection = FlowReadingDirection.automatic,
    this.chapterKey,
    this.chapterTitles = const {},
    this.leadingAnchors = const {},
    this.footnoteAnchors = const {},
    this.chapterLayoutFeatures = const {},
    this.chapterKeyPrefixes = const {},
    List<({String title, String reference})> navigation = const [],
  }) : _files = List.unmodifiable(files) {
    if (_files.isEmpty) throw const FormatException('No readable content');
    for (final (index, file) in _files.indexed) {
      final key = normalizeEpubPath(file.key);
      if (_chapterPaths.containsKey(key)) {
        throw const FormatException('Duplicate content paths');
      }
      _chapterPaths[key] = index;
    }
    for (final point in navigation) {
      final target = link(_files.first.key, point.reference);
      if (target != null) {
        _contents.add(
          FlowTableOfContentsEntry(
            title: point.title,
            chapterIndex: target.chapterIndex,
            anchor: target.anchor,
          ),
        );
      }
    }
  }

  final String formatKey;
  final List<MapEntry<String, String>> _files;

  /// 仅对内存中已重建的章节有效，不调用外部读取器。
  MapEntry<String, String> embeddedChapter(int index) => _files[index];
  final PublicationInspection inspection;

  /// 输入作用域提供的正文读取器；未提供时使用内存中的文件正文。
  ///
  /// 按路径读取且不缓存，调用方应等待所有读取完成后再关闭输入。
  final Future<String> Function(String path)? readMarkup;

  /// 预扫描得到的源码长度，用于无正文章头的阅读时长估计。
  final Map<String, int> markupLengths;

  /// 输入作用域内的按需二进制资源读取器，缺省使用 [resources]。
  ///
  /// 每次内容解析只缓存其请求过的资源，搜索不读取二进制。
  final EpubStyleResource? Function(String path)? readResource;
  final Map<String, EpubStyleResource> resources;

  /// 输入作用域内的按需 CSS 读取器，缺省使用 [styles]。
  final String? Function(String path)? readCss;
  final Map<String, String> styles;
  final String? Function(String?, String?) resolvePath;
  final bool preserveBlockStyles;
  final FlowListMarkerMode listMarkerMode;
  final FlowReadingDirection pageDirection;
  final String Function(String path)? chapterKey;
  final Map<String, String> chapterTitles;
  final Map<String, List<String>> leadingAnchors;
  final Map<String, Set<String>> footnoteAnchors;
  final Map<String, Set<FlowLayoutFeature>> chapterLayoutFeatures;
  final Map<String, String> chapterKeyPrefixes;
  final _chapterPaths = <String, int>{};
  final _contents = <FlowTableOfContentsEntry>[];

  FlowDocument document(String publicationId) => FlowDocument(
    publicationId: publicationId,
    pageDirection: pageDirection,
    chapters: [
      for (final (index, file) in _files.indexed)
        FlowChapter(
          index: index,
          title: _title(index),
          text: '',
          sourceKey: _key(index),
          estimatedCharacterCount:
              (markupLengths[file.key] ?? file.value.length) ~/ 2,
        ),
    ],
    tableOfContents: List.unmodifiable(_contents),
  );

  String _key(int index) =>
      chapterKey?.call(normalizeEpubPath(_files[index].key)) ??
      '$formatKey:${normalizeEpubPath(_files[index].key)}';

  String _title(int index) =>
      chapterTitles[_files[index].key] ??
      _contents
          .where((entry) => entry.chapterIndex == index)
          .firstOrNull
          ?.title ??
      'Chapter ${index + 1}';

  FlowLinkTarget? link(String source, String reference) {
    final uri = Uri.tryParse(reference);
    if (uri == null) return null;
    try {
      final targetPath = resolvePath(source, reference);
      final index = _chapterPaths[targetPath];
      if (index == null) return null;
      return FlowLinkTarget(
        chapterIndex: index,
        anchor: uri.fragment.isEmpty ? null : Uri.decodeComponent(uri.fragment),
        isFootnote:
            footnoteAnchors[targetPath]?.contains(
              Uri.decodeComponent(uri.fragment),
            ) ==
            true,
      );
    } on FormatException {
      return null;
    }
  }

  Future<String> _markup(int index) async =>
      await readMarkup?.call(_files[index].key) ?? _files[index].value;

  bool get inlineImages => formatKey == 'epub';

  bool prepareMedia(dom.Document document, int index) => formatKey == 'epub';

  Future<(FlowHtmlContent, List<FlowEmbeddedFont>, bool)> _content(
    int index, {
    required bool resources,
  }) async {
    final file = _files[index];
    final document = html.parse(await _markup(index));
    if (_conversionLogger.isLoggable(Level.FINEST)) {
      _conversionLogger.finest('EPUB content $index markup parsed.');
    }
    final loaded = <String, EpubStyleResource?>{};
    EpubStyleResource? resolveResource(String? target) {
      if (!resources || target == null) return null;
      return loaded.putIfAbsent(
        target,
        () => readResource?.call(target) ?? this.resources[target],
      );
    }

    // 样式可能影响正文空白，搜索与阅读均执行同一 CSS 转换。
    final fonts = await EpubStyleResolver(
      resolvePath: resolvePath,
      readCss: (target) async => readCss?.call(target) ?? styles[target],
      readResource: (target) async => resolveResource(target),
    ).resolve(document, file.key);
    if (_conversionLogger.isLoggable(Level.FINEST)) {
      _conversionLogger.finest('EPUB content $index styles resolved.');
    }
    final hasMedia = prepareMedia(document, index);
    var content = parseFlowHtml(
      document.outerHtml,
      includeImages: resources,
      inlineImages: inlineImages,
      mediaChapter: hasMedia ? index : null,
      preserveBlockStyles: preserveBlockStyles,
      listMarkerMode: listMarkerMode,
      resolveLink: (reference) => link(file.key, reference),
      resolveImage: resources
          ? (reference) {
              final target = resolvePath(file.key, reference);
              final resource = resolveResource(target);
              if (resource == null) return null;
              if (resource.mimeType == 'image/svg+xml' ||
                  looksLikeSvg(resource.bytes)) {
                try {
                  return LocalSvgImage(resource.bytes)
                      .prepare(
                        resolveRaster: (reference) =>
                            resolveResource(resolvePath(target, reference))
                                ?.bytes,
                      )
                      .bytes;
                } on FormatException {
                  return null;
                }
              }
              return resource.bytes;
            }
          : null,
    );
    final headings = leadingAnchors[file.key];
    if (_conversionLogger.isLoggable(Level.FINEST)) {
      _conversionLogger.finest('EPUB content $index blocks parsed.');
    }
    if (headings != null && headings.isNotEmpty) {
      final anchors = Map<String, List<int>>.from(content.anchors);
      for (final name in headings) {
        anchors[name] = List.unmodifiable([0, ...anchors[name] ?? <int>[]]);
      }
      content = FlowHtmlContent(
        blocks: content.blocks,
        anchors: Map.unmodifiable(anchors),
        layoutFeatures: content.layoutFeatures,
        requiresSpatialLayout: content.requiresSpatialLayout,
      );
    }
    final mixed =
        resources && formatKey == 'epub' && flowHasMixedImages(document);
    return (content, fonts, mixed);
  }

  Future<FlowChapter> chapter(int index, {bool textOnly = false}) async {
    final (content, fonts, mixed) = await _content(index, resources: !textOnly);
    return _chapter(index, content, fonts, mixed, textOnly: textOnly);
  }

  FlowChapter _chapter(
    int index,
    FlowHtmlContent content,
    List<FlowEmbeddedFont> fonts,
    bool mixed, {
    bool textOnly = false,
  }) => FlowChapter(
    index: index,
    title: _title(index),
    sourceKey: _key(index),
    text: content.text,
    blocks: textOnly ? const [] : content.blocks,
    hasMixedImages: mixed,
    requiresSpatialLayout: content.requiresSpatialLayout,
    layoutFeatures: {
      ...content.layoutFeatures,
      ...chapterLayoutFeatures[_files[index].key] ?? <FlowLayoutFeature>{},
    },
    embeddedFonts: fonts,
  );

  Future<ConvertedFlowBook> snapshot(
    String publicationId, {
    bool Function()? isCancelled,
  }) async {
    final chapters = <FlowChapter>[];
    final index = await snapshotTo(
      publicationId,
      writeChapter: (chapter) async => chapters.add(chapter),
      isCancelled: isCancelled,
    );
    return ConvertedFlowBook(
      document: FlowDocument(
        publicationId: publicationId,
        chapters: List.unmodifiable(chapters),
        tableOfContents: index.document.tableOfContents,
        pageDirection: index.document.pageDirection,
      ),
      anchors: index.anchors,
      footnotes: index.footnotes,
      chapterKeyPrefixes: index.chapterKeyPrefixes,
    );
  }

  /// 逐章写出快照并返回不含正文树和资源的索引。
  ///
  /// 等待 [writeChapter] 完成后才处理下一章；失败或取消时不返回完整索引。
  /// 调用方应写入暂存区域，并负责清理已写出的部分章节，全部成功后再发布。
  /// 此入口不保留已交付章节的渲染树，但解析器仍持有输入包的源码与资源。
  Future<ConvertedFlowBookIndex> snapshotTo(
    String publicationId, {
    required Future<void> Function(FlowChapter chapter) writeChapter,
    bool Function()? isCancelled,
  }) async {
    final chapters = <FlowChapter>[];
    final digests = <String>[];
    final anchors = <Map<String, List<int>>>[];
    final notes = [
      for (var i = 0; i < _files.length; i++) <String, FlowFootnote>{},
    ];
    final targets = <int, Set<String>>{};
    void checkCancelled() {
      if (isCancelled?.call() == true) {
        throw const FlowConversionCancelled();
      }
    }

    for (var i = 0; i < _files.length; i++) {
      checkCancelled();
      final (content, fonts, mixed) = await _content(i, resources: true);
      final chapter = _chapter(i, content, fonts, mixed);
      final text = FlowTextIndex(chapter).text;
      chapters.add(
        FlowChapter(
          index: chapter.index,
          title: chapter.title,
          text: '',
          sourceKey: chapter.sourceKey,
          estimatedCharacterCount: text.length,
          layoutFeatures: Set.unmodifiable(chapter.layoutFeatures),
          hasMixedImages: chapter.hasMixedImages,
          requiresSpatialLayout: chapter.requiresSpatialLayout,
        ),
      );
      digests.add(sha256.convert(utf8.encode(text)).toString());
      anchors.add(
        Map.unmodifiable(
          content.anchors.map(
            (key, offsets) => MapEntry(key, List<int>.unmodifiable(offsets)),
          ),
        ),
      );
      for (final run in _allInlines(content.blocks)) {
        final target = run.linkTarget;
        if (target != null && target.isFootnote && target.anchor != null) {
          (targets[target.chapterIndex] ??= {}).add(target.anchor!);
        }
      }
      final declared = footnoteAnchors[_files[i].key];
      if (declared != null) (targets[i] ??= {}).addAll(declared);
      checkCancelled();
      await writeChapter(chapter);
      checkCancelled();
    }
    if (targets.values.fold(0, (count, values) => count + values.length) >
        1024) {
      throw const FormatException('Flow footnote count exceeded');
    }
    var noteCharacters = 0;
    for (final entry in targets.entries) {
      checkCancelled();
      if (entry.key < 0 || entry.key >= _files.length) continue;
      final document = html.parse(await _markup(entry.key));
      final nodes = <String, dom.Element>{};
      for (final node
          in document.body?.querySelectorAll('[id], a[name]') ??
              <dom.Element>[]) {
        for (final name in [
          node.id,
          if (node.localName == 'a') node.attributes['name'] ?? '',
        ]) {
          if (entry.value.contains(name)) nodes[name] = node;
        }
      }
      for (final anchor in entry.value) {
        checkCancelled();
        if (anchors[entry.key][anchor]?.length != 1) continue;
        final selected = nodes[anchor];
        if (selected != null) {
          final source = selected.outerHtml;
          noteCharacters += source.length;
          if (noteCharacters > 4 * 1024 * 1024) {
            throw const FormatException('Flow footnote budget exceeded');
          }
          notes[entry.key][anchor] = _footnote(entry.key, source);
        }
      }
    }
    checkCancelled();
    final index = document(publicationId);
    return ConvertedFlowBookIndex(
      canonicalTextDigests: List.unmodifiable(digests),
      chapterKeyPrefixes: Map.unmodifiable(chapterKeyPrefixes),
      document: FlowDocument(
        publicationId: publicationId,
        chapters: List.unmodifiable(chapters),
        tableOfContents: index.tableOfContents,
        pageDirection: index.pageDirection,
      ),
      anchors: List.unmodifiable(anchors),
      footnotes: List.unmodifiable(
        notes.map((value) => Map<String, FlowFootnote>.unmodifiable(value)),
      ),
    );
  }

  FlowFootnote _footnote(int index, String source) {
    final note = parseFlowHtml(
      source,
      preserveBlockStyles: preserveBlockStyles,
      listMarkerMode: listMarkerMode,
      resolveLink: (reference) => link(_files[index].key, reference),
    );
    return FlowFootnote(
      text: note.text,
      links: [
        for (final run in _allInlines(note.blocks))
          if (run.linkTarget case final destination?)
            FlowFootnoteLink(label: run.text.trim(), target: destination),
      ],
    );
  }

  Iterable<FlowInline> _allInlines(Iterable<FlowBlock> blocks) sync* {
    for (final block in blocks) {
      yield* _inlineTree(block.inlines);
      if (block.table case final table?) {
        for (final row in table.cellInlines) {
          for (final cell in row) {
            yield* _inlineTree(cell);
          }
        }
      }
      yield* _allInlines(block.children);
    }
  }

  Iterable<FlowInline> _inlineTree(Iterable<FlowInline> runs) sync* {
    for (final run in runs) {
      yield run;
      if (run.table case final table?) {
        for (final row in table.cellInlines) {
          for (final cell in row) {
            yield* _inlineTree(cell);
          }
        }
      }
    }
  }

  Future<FlowLinkContent?> linkContent(FlowLinkTarget target) async {
    if (target.chapterIndex < 0 || target.chapterIndex >= _files.length) {
      return null;
    }
    if (target.isFootnote && target.anchor?.isNotEmpty != true) return null;
    final (content, _, _) = await _content(target.chapterIndex, resources: false);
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
    FlowFootnote? footnote;
    if (target.isFootnote ||
        footnoteAnchors[_files[target.chapterIndex].key]?.contains(
              target.anchor,
            ) ==
            true) {
      final document = html.parse(await _markup(target.chapterIndex));
      final selected = document.body
          ?.querySelectorAll('[id], a[name]')
          .where(
            (element) =>
                element.id == target.anchor ||
                element.localName == 'a' &&
                    element.attributes['name'] == target.anchor,
          )
          .firstOrNull;
      if (selected == null) return null;
      footnote = _footnote(target.chapterIndex, selected.outerHtml);
    }
    return FlowLinkContent(
      footnote: footnote,
      locator: TextOffsetLocator(
        chapterIndex: target.chapterIndex,
        offset: 0,
        chapterId: index.chapterKey,
        textRange: index.range(offset, offset),
      ),
    );
  }
}
