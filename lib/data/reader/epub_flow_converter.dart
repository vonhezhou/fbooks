import 'dart:typed_data';
import 'dart:io';
import 'dart:convert';

import 'package:archive/archive_io.dart';
import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/epub_book_opener.dart';
import 'package:fbooks/data/fonts/font_validation.dart';
import 'package:fbooks/data/reader/epub_font_obfuscation.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/flow_formula_codec.dart';
import 'package:fbooks/data/reader/epub_reading_direction.dart';
import 'package:fbooks/data/reader/epub_layout_features.dart';
import 'package:fbooks/data/reader/epub_media_format.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/data/reader/local_svg_image.dart';
import 'package:fbooks/data/reader/markup_document.dart';
import 'package:fbooks/data/reader/mathml_formula.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:path/path.dart' as path;
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

part 'epub_web_chapter.dart';

enum EpubConversionNotice { authorStylesReduced, activeContentRemoved }

class EpubFlowConversion {
  const EpubFlowConversion({
    required this.book,
    required this.notices,
    required this.unavailableResources,
  });

  final HtmlFlowBook book;
  final Map<String, Set<EpubConversionNotice>> notices;
  final Set<String> unavailableResources;
}

// EPUB 输入清洗入口；正式会话通过独立工厂执行产物发布与旧定位预检。
class EpubFlowConverter {
  static const maxArchiveBytes = 64 * 1024 * 1024;
  static const maxExpandedBytes = 128 * 1024 * 1024;
  static const maxEntryBytes = 16 * 1024 * 1024;
  static const maxEntries = 4096;
  static const maxResourceCacheBytes = 8 * 1024 * 1024;
  static const maxStylesheetCacheBytes = 2 * 1024 * 1024;
  static const maxNodes = 100000;
  static const maxDepth = 128;

  Future<EpubFlowConversion> convert(Uint8List bytes) =>
      _read(bytes, (conversion) async => conversion);

  /// 在输入有效期内按需重读清洗源码，不保留整书清洗后的 HTML。
  ///
  /// 回调必须等待全部读取完成；返回后正文读取被拒绝。ZIP、CSS 与资源仍随书持有。
  Future<T> use<T>(
    Uint8List bytes,
    Future<T> Function(EpubFlowConversion conversion) consume,
  ) => _read(bytes, consume, lazyMarkup: true);

  Future<T> _read<T>(
    Uint8List bytes,
    Future<T> Function(EpubFlowConversion conversion) consume, {
    bool lazyMarkup = false,
  }) async {
    _validateArchive(InputMemoryStream(bytes));
    final book = await openEpubBook(bytes);
    try {
      return await _readBook(book, consume, lazyMarkup: lazyMarkup);
    } finally {
      await book.epubArchive.clear();
    }
  }

  /// 在文件流作用域内转换，不将完整 ZIP 读入内存。
  ///
  /// [file] 须是调用方保护的不可变输入快照；回调完成后关闭 archive 和文件流。
  Future<T> useFile<T>(
    File file,
    Future<T> Function(EpubFlowConversion conversion) consume,
  ) => _useArchive(file, (book) => _readBook(book, consume, lazyMarkup: true));

  Future<T> _useArchive<T>(
    File file,
    Future<T> Function(EpubBookRef) consume,
  ) async {
    final input = InputFileStream(file.path);
    Archive? archive;
    try {
      _validateArchive(input);
      input.position = 0;
      archive = ZipDecoder().decodeStream(input);
      final book = await openEpubArchive(archive);
      return await consume(book);
    } finally {
      try {
        await archive?.clear();
      } finally {
        await input.close();
      }
    }
  }

  EpubFontObfuscation _fontObfuscation(
    EpubBookRef book,
    ({String path, XmlDocument document}) packageXml,
  ) {
    final encryption = book.epubArchive.findFile('META-INF/encryption.xml');
    return EpubFontObfuscation.parse(
      encryptionXml: encryption == null
          ? null
          : decodeMarkupText(Uint8List.fromList(encryption.content)),
      package: packageXml.document,
      packagePath: packageXml.path,
    );
  }

  Future<T> _readBook<T>(
    EpubBookRef book,
    Future<T> Function(EpubFlowConversion conversion) consume, {
    required bool lazyMarkup,
  }) async {
    var closed = false;
    final resourceCache = _DecodedInputCache<EpubStyleResource>(
      maxResourceCacheBytes,
      (resource) => resource.bytes.length,
    );
    final cssCache = _DecodedInputCache<String>(
      maxStylesheetCacheBytes,
      (source) => source.length * 2,
    );
    try {
      final content = book.content;
      final package = book.schema?.package;
      if (content == null || package == null) {
        throw const FormatException('Missing EPUB content');
      }
      final manifest = {
        for (final item in package.manifest?.items ?? <EpubManifestItem>[])
          item.id: item,
      };
      final files = <MapEntry<String, String>>[];
      final markupLengths = <String, int>{};
      final notices = <String, Set<EpubConversionNotice>>{};
      final titles = <String, String>{};
      final headings = <String, List<String>>{};
      final footnotes = <String, Set<String>>{};
      final layouts = <String, Set<FlowLayoutFeature>>{};
      final packageXml = readEpubPackageXml(book);
      if (packageXml == null) {
        throw const FormatException('Missing EPUB package');
      }
      final obfuscation = _fontObfuscation(book, packageXml);
      final legacyPrefixes = <String, Set<String>>{};
      List<EpubChapterRef> pendingLegacy;
      try {
        pendingLegacy = book.getChapters().toList();
      } on Exception {
        // 旧解析器不支持某些合法嵌套 NCX；缺少兼容追溯会阻止旧数据映射，
        // 但不能让这个可选结果阻断已能按 spine 解析的新转换路径。
        pendingLegacy = [];
      }
      while (pendingLegacy.isNotEmpty) {
        final chapter = pendingLegacy.removeLast();
        final fileName = chapter.epubTextContentFileRef?.fileName;
        final sourceName = chapter.contentFileName;
        if (fileName != null && sourceName != null) {
          (legacyPrefixes[fileName] ??= {}).add(
            'epub:${normalizeEpubPath(sourceName)}#',
          );
        }
        pendingLegacy.addAll(chapter.subChapters);
      }
      final keyPrefixes = <String, String>{};
      final visited = <String>{};
      for (final item in package.spine?.items ?? <EpubSpineItemRef>[]) {
        final reference = manifest[item.idRef];
        if (book.schema!.navigation == null &&
            !hasEpubChapter(book, reference?.href)) {
          continue;
        }
        final name = resolveEpubPath('book.opf', reference?.href);
        final source = content.html[name];
        if (name == null || source == null || !visited.add(name)) {
          throw const FormatException('Invalid EPUB spine reference');
        }
        final prepared = _prepareMarkup(
          lazyMarkup
              ? _readSource(source.getContentFileEntry())
              : await source.readContentAsText(),
        );
        notices[name] = Set.unmodifiable(prepared.notices);
        if (prepared.title case final title? when title.isNotEmpty) {
          titles[name] = title;
        } else if (book.schema!.navigation == null &&
            prepared.documentTitle.isNotEmpty) {
          titles[name] = prepared.documentTitle;
        }
        headings[name] = prepared.headingAnchors;
        footnotes[name] = prepared.footnoteAnchors;
        if (epubUsesFixedLayout(
          book,
          path.posix.join(book.schema?.contentDirectoryPath ?? '', name),
          packageXml: packageXml,
        )) {
          layouts[name] = const {FlowLayoutFeature.fixedLayout};
        }
        markupLengths[name] = prepared.markup.length;
        files.add(MapEntry(name, lazyMarkup ? '' : prepared.markup));
        for (final prefix in legacyPrefixes[source.fileName] ?? <String>{}) {
          keyPrefixes[prefix] =
              'epub:${normalizeEpubPath(path.posix.join(book.schema?.contentDirectoryPath ?? '', name))}#';
        }
      }
      if (files.isEmpty) {
        throw const FormatException('No readable EPUB spine');
      }
      final styles = <String, String>{};
      final cssReaders = <String, String Function()>{};
      final unavailable = <String>{};
      for (final entry in content.css.entries) {
        try {
          final key = normalizeEpubPath(entry.key);
          if (lazyMarkup) {
            String load() => _readSource(entry.value.getContentFileEntry());
            load();
            cssReaders[key] = load;
          } else {
            styles[key] = await entry.value.readContentAsText();
          }
        } on Exception {
          unavailable.add(entry.key);
        }
      }
      final resources = <String, EpubStyleResource>{};
      final resourceReaders = <String, EpubStyleResource Function()>{};
      final fontFiles = {
        ...content.fonts,
        // epub_pro 尚未将现代 font/ttf、font/otf 等 MIME 别名归入 fonts。
        for (final entry in content.allFiles.entries)
          if (EpubFontObfuscation.isSupportedFont(entry.value.contentMimeType))
            entry.key: entry.value,
      };
      for (final entry in {...content.images, ...fontFiles}.entries) {
        try {
          final fullPath = normalizeEpubPath(
            path.posix.join(
              path.posix.dirname(packageXml.path),
              entry.value.fileName ?? entry.key,
            ),
          );
          EpubStyleResource load() {
            final bytes = obfuscation.decode(
              fullPath,
              lazyMarkup
                  ? _readBytes(entry.value.getContentFileEntry())
                  : Uint8List.fromList(entry.value.getContentStream()),
            );
            if (obfuscation.contains(fullPath)) validateFont(bytes);
            return (
              bytes: bytes,
              mimeType:
                  entry.value.contentMimeType ?? 'application/octet-stream',
            );
          }

          final key = normalizeEpubPath(entry.value.fileName ?? entry.key);
          if (lazyMarkup) {
            // 仍预检所有声明资源以保留诊断；仅登记读取器，不累计解码后的整书字节。
            load();
            resourceReaders[key] = load;
          } else {
            resources[key] = load();
          }
        } on Exception {
          unavailable.add(entry.key);
        }
      }
      final navigation = await _navigation(book);
      navigation.removeWhere(
        (item) => !visited.contains(resolveEpubPath('book.opf', item.reference)),
      );
      if (navigation.isEmpty) {
        for (final (index, file) in files.indexed) {
          final name = path.posix.basenameWithoutExtension(file.key).trim();
          navigation.add((
            title: titles[file.key] ?? (name.isEmpty ? 'Chapter ${index + 1}' : name),
            reference: Uri(path: file.key).toString(),
          ));
        }
      }
      final relativeNavigation = [
        for (final entry in navigation)
          (
            title: entry.title,
            reference: _relativeReference(files.first.key, entry.reference),
          ),
      ];
      final directory = book.schema?.contentDirectoryPath ?? '';
      final converted = HtmlFlowBook(
        formatKey: 'epub',
        files: files,
        markupLengths: Map.unmodifiable(markupLengths),
        readMarkup: lazyMarkup
            ? (name) async {
                if (closed) throw StateError('EPUB source scope is closed');
                return _prepareMarkup(
                  _readSource(content.html[name]!.getContentFileEntry()),
                ).markup;
              }
            : null,
        inspection: PublicationInspection(
          metadata: PublicationMetadataPatch(
            title: book.title,
            authors: book.authors,
          ),
        ),
        resources: resources,
        readResource: lazyMarkup
            ? (name) {
                if (closed) throw StateError('EPUB source scope is closed');
                return resourceCache.read(
                  name,
                  () => resourceReaders[name]?.call(),
                );
              }
            : null,
        styles: styles,
        readCss: lazyMarkup
            ? (name) {
                if (closed) throw StateError('EPUB source scope is closed');
                return cssCache.read(name, () => cssReaders[name]?.call());
              }
            : null,
        navigation: relativeNavigation,
        preserveBlockStyles: true,
        listMarkerMode: FlowListMarkerMode.decoration,
        chapterTitles: Map.unmodifiable(titles),
        leadingAnchors: Map.unmodifiable(headings),
        footnoteAnchors: Map.unmodifiable(footnotes),
        chapterLayoutFeatures: Map.unmodifiable(layouts),
        chapterKeyPrefixes: Map.unmodifiable(keyPrefixes),
        pageDirection: epubReadingDirection(book),
        chapterKey: (name) =>
            'epub:${normalizeEpubPath(path.posix.join(directory, name))}#',
      );
      return await consume(
        EpubFlowConversion(
          book: converted,
          notices: Map.unmodifiable(notices),
          unavailableResources: Set.unmodifiable(unavailable),
        ),
      );
    } finally {
      closed = true;
      resourceCache.clear();
      cssCache.clear();
    }
  }

  // 只释放已解压内容，保留压缩入口供后续章／脚注重读；不能 clear 整个 entry。
  String _readSource(ArchiveFile entry) => utf8.decode(_readBytes(entry));

  Uint8List _readBytes(ArchiveFile entry) {
    final output = OutputMemoryStream();
    entry.writeContent(output, freeMemory: true);
    final bytes = output.getBytes();
    if (bytes.isEmpty) throw const FormatException('Empty EPUB content');
    // 资源可能随整书存活，不能让小资源持有输出流预留的整块缓冲区。
    return Uint8List.fromList(bytes);
  }

  Future<List<({String title, String reference})>> _navigation(
    EpubBookRef book,
  ) async {
    // 已判定不可用的目录不能在转换阶段再次读取。
    if (book.schema!.navigation == null) return [];
    final package = book.schema!.package!;
    final items = package.manifest?.items ?? <EpubManifestItem>[];
    final nav =
        items
            .where(
              (item) =>
                  (item.properties ?? '').split(RegExp(r'\s+')).contains('nav'),
            )
            .firstOrNull ??
        items
            .where((item) => item.id == package.spine?.tableOfContents)
            .firstOrNull;
    final name = resolveEpubPath('book.opf', nav?.href);
    final source = book.content!.allFiles[name];
    if (name == null || source == null) return [];
    final markup = await source.readContentAsText();
    final entries = <({String title, String reference})>[];
    void add(String title, String? reference) {
      final target = resolveEpubPath(name, reference);
      final uri = reference == null ? null : Uri.tryParse(reference);
      if (target == null || uri == null) return;
      entries.add((
        title: title,
        reference: Uri(
          path: target,
          fragment: uri.hasFragment ? uri.fragment : null,
        ).toString(),
      ));
    }

    if (nav?.mediaType == 'application/x-dtbncx+xml') {
      final document = XmlDocument.parse(markup);
      for (final point in document.descendants.whereType<XmlElement>().where(
        (node) => node.name.local == 'navPoint',
      )) {
        final label = point.childElements
            .where((node) => node.name.local == 'navLabel')
            .firstOrNull;
        final content = point.childElements
            .where((node) => node.name.local == 'content')
            .firstOrNull;
        add(label?.innerText.trim() ?? '', content?.getAttribute('src'));
      }
    } else {
      final document = html.parse(markup);
      final navs = document.querySelectorAll('nav');
      final toc =
          navs
              .where(
                (node) =>
                    node.attributes['epub:type']
                            ?.split(RegExp(r'\s+'))
                            .contains('toc') ==
                        true ||
                    node.attributes['role'] == 'doc-toc',
              )
              .firstOrNull ??
          navs.firstOrNull;
      for (final link in toc?.querySelectorAll('a[href]') ?? <dom.Element>[]) {
        add(link.text.trim(), link.attributes['href']);
      }
    }
    return entries;
  }

  String _relativeReference(String source, String reference) {
    final uri = Uri.parse(reference);
    return Uri(
      path: path.posix.relative(uri.path, from: path.posix.dirname(source)),
      fragment: uri.hasFragment ? uri.fragment : null,
    ).toString();
  }

  void _validateArchive(InputStream input) {
    if (input.length > maxArchiveBytes) {
      throw const FormatException('EPUB archive budget exceeded');
    }
    final directory = ZipDirectory();
    var total = 0;
    var count = 0;
    final names = <String>{};
    for (final header in directory.headers(
      input.subset(position: 0),
      files: true,
    )) {
      final name = header.filename;
      total += header.uncompressedSize;
      count++;
      if (count > maxEntries ||
          header.uncompressedSize > maxEntryBytes ||
          total > maxExpandedBytes) {
        throw const FormatException('EPUB expanded budget exceeded');
      }
      if (name.contains('\\') ||
          name.contains(':') ||
          name.startsWith('/') ||
          path.posix.normalize(name).startsWith('../') ||
          name == '..' ||
          !names.add(path.posix.normalize(name))) {
        throw const FormatException('Invalid EPUB archive path');
      }
      if ((header.externalFileAttributes >> 16) & 0xf000 == 0xa000 ||
          header.generalPurposeBitFlag & 1 != 0) {
        throw const FormatException('Unsupported EPUB archive entry');
      }
      if (path.posix.normalize(name) == 'META-INF/encryption.xml' &&
          name != 'META-INF/encryption.xml') {
        throw const FormatException('Invalid EPUB encryption control path');
      }
    }
    // 先完成全包体积检查，再解压关键 XML，避免深层目录在第三方 DOM 构建前耗尽栈。
    for (final header in directory.headers(input.subset(position: 0))) {
      if (!const {
        '.xml',
        '.opf',
        '.ncx',
      }.contains(path.posix.extension(header.filename).toLowerCase())) {
        continue;
      }
      try {
        _validateXml(decodeMarkupText(header.file!.getStream().toUint8List()));
      } on XmlException {
        // 损坏的 NCX 由目录解析器降级；深度和节点预算错误仍需拒绝。
        if (!header.filename.toLowerCase().endsWith('.ncx')) rethrow;
      }
    }
  }

  void _validateXml(String source) {
    var depth = 0;
    var nodes = 0;
    for (final event in parseEvents(
      source,
      validateNesting: true,
      validateDocument: true,
    )) {
      if (++nodes > maxNodes) {
        throw const FormatException('EPUB XML budget exceeded');
      }
      if (event is XmlStartElementEvent) {
        if (depth + 1 > maxDepth) {
          throw const FormatException('EPUB XML depth exceeded');
        }
        if (!event.isSelfClosing) depth++;
      } else if (event is XmlEndElementEvent) {
        depth--;
      }
    }
  }

  dom.Document passiveDocument(String source) => _passiveDocument(source).$1;

  (dom.Document, Set<EpubConversionNotice>) _passiveDocument(String source) {
    final document = html.parse(source);
    final notices = <EpubConversionNotice>{};
    final pending = <(dom.Node, int)>[(document, 0)];
    var count = 0;
    while (pending.isNotEmpty) {
      final (node, depth) = pending.removeLast();
      if (++count > maxNodes || depth > maxDepth) {
        throw const FormatException('EPUB markup budget exceeded');
      }
      for (final child in node.nodes) {
        pending.add((child, depth + 1));
      }
    }
    for (final element in document.querySelectorAll('*')) {
      if (const {
        'script',
        'iframe',
        'object',
        'embed',
      }.contains(element.localName)) {
        notices.add(EpubConversionNotice.activeContentRemoved);
        element.remove();
      }
      final events = element.attributes.keys
          .where((key) => key.toString().toLowerCase().startsWith('on'))
          .toList();
      if (events.isNotEmpty) {
        notices.add(EpubConversionNotice.activeContentRemoved);
      }
      for (final event in events) {
        element.attributes.remove(event);
      }
      if (element.localName == 'style' ||
          element.localName == 'link' &&
              element.attributes['rel']?.toLowerCase() == 'stylesheet' ||
          element.attributes.containsKey('style')) {
        notices.add(EpubConversionNotice.authorStylesReduced);
      }
    }
    return (document, notices);
  }

  ({
    String markup,
    Set<EpubConversionNotice> notices,
    String? title,
    String documentTitle,
    List<String> headingAnchors,
    Set<String> footnoteAnchors,
  })
  _prepareMarkup(String source) {
    final (document, notices) = _passiveDocument(source);
    indexFlowMedia(document);
    // 原始输入不能伪造阅读器专用公式标签，沿用旧 EPUB 入口的展开规则。
    for (final element in document.querySelectorAll(flowFormulaTag)) {
      element.replaceWith(dom.Text(element.text));
    }
    Set<String> names(dom.Element node) => {
      if (node.id.isNotEmpty) node.id,
      if (node.localName == 'a' && node.attributes['name']?.isNotEmpty == true)
        node.attributes['name']!,
    };
    final heading = document.querySelector('h1,h2,h3');
    final headingAnchors = <String>[];
    String? title;
    if (heading != null) {
      final copy = heading.clone(true);
      final formulas = copy.querySelectorAll('*').where(isMathMlRoot).toList();
      for (final formula in formulas) {
        formula.replaceWith(dom.Text(''));
      }
      title = copy.text.trim();
      if (heading.querySelector('audio, video') == null &&
          !heading.querySelectorAll('*').any(isMathMlRoot)) {
        for (final node in [heading, ...heading.querySelectorAll('*')]) {
          headingAnchors.addAll(names(node));
        }
        heading.remove();
      }
    }
    final footnoteAnchors = <String>{};
    for (final node
        in document.body?.querySelectorAll('*') ?? <dom.Element>[]) {
      final types = (node.attributes['epub:type'] ?? '').split(RegExp(r'\s+'));
      if (types.contains('footnote') ||
          types.contains('endnote') ||
          const {
            'doc-footnote',
            'doc-endnote',
          }.contains(node.attributes['role'])) {
        footnoteAnchors.addAll(names(node));
      }
    }
    return (
      markup: document.outerHtml,
      notices: notices,
      title: title,
      documentTitle: document.head?.querySelector('title')?.text.trim() ?? '',
      headingAnchors: List.unmodifiable(headingAnchors),
      footnoteAnchors: Set.unmodifiable(footnoteAnchors),
    );
  }
}

// 仅缓存源解码值，不承担当前章／输出树／平台字体的总内存预算。
class _DecodedInputCache<T extends Object> {
  _DecodedInputCache(this.maxBytes, this.sizeOf);
  final int maxBytes;
  final int Function(T) sizeOf;
  final _entries = <String, T>{};
  var _bytes = 0;

  T? read(String name, T? Function() load) {
    final cached = _entries.remove(name);
    if (cached != null) {
      _entries[name] = cached;
      return cached;
    }
    final value = load();
    if (value != null) {
      final size = sizeOf(value);
      if (size <= maxBytes) {
        while (_bytes + size > maxBytes) {
          _bytes -= sizeOf(_entries.remove(_entries.keys.first)!);
        }
        _entries[name] = value;
        _bytes += size;
      }
    }
    return value;
  }

  void clear() {
    _entries.clear();
    _bytes = 0;
  }
}
