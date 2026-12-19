part of 'epub_flow_converter.dart';

/// 单章资源只在回调内可读。宿主还须禁用书籍脚本、限制导航并执行内容安全策略。
class EpubWebChapter {
  EpubWebChapter._(this.location, this.isFixedLayout, this._read);

  final Uri location;
  final bool isFixedLayout;
  final EpubStyleResource? Function(Uri) _read;
  static int _nextId = 0;

  EpubStyleResource? read(Uri request) {
    if (request.scheme != location.scheme ||
        request.authority != location.authority ||
        request.hasQuery ||
        request.hasFragment) {
      return null;
    }
    return _read(request);
  }

  static const _media = {
    'text/css',
    'image/jpeg',
    'image/png',
    'image/gif',
    'image/webp',
    'image/svg+xml',
  };
}

extension EpubWebSource on EpubFlowConverter {
  /// [file] 由调用方保持为只读快照。只发布指定 spine 项及 OPF 声明的静态资源。
  Future<T> useWebChapter<T>(
    File file,
    int spineIndex,
    Future<T> Function(EpubWebChapter chapter) consume, {
    String? chapterKey,
    String? host,
  }) => _useArchive(file, (book) async {
    final package = readEpubPackageXml(book);
    final opf = book.schema?.package;
    final spine = opf?.spine?.items;
    final manifest = opf?.manifest?.items;
    if (package == null || manifest == null || spine == null) {
      throw const FormatException('Missing EPUB package');
    }
    // NCX 章节序号不一定等于 spine 顺序。仅允许唯一匹配的原文路径。
    if (chapterKey != null) {
      final matches = manifest.where((item) {
        final href = item.href;
        if (href == null || item.mediaType != 'application/xhtml+xml') {
          return false;
        }
        return [
          href,
          Uri.decodeFull(href),
          ?resolveEpubPath(package.path, href),
        ].any(
          (path) => chapterKey.startsWith('epub:${normalizeEpubPath(path)}#'),
        );
      }).singleOrNull;
      final id = matches?.id;
      if (id == null || spine.where((e) => e.idRef == id).length != 1) {
        throw const FormatException('Unmatched EPUB chapter');
      }
      spineIndex = spine.indexWhere((entry) => entry.idRef == id);
    }
    if (spineIndex < 0 || spineIndex >= spine.length) {
      throw const FormatException('Missing EPUB spine item');
    }
    final target = spine[spineIndex].idRef;
    if (target == null || target.isEmpty) {
      throw const FormatException('Invalid EPUB spine target');
    }
    final fonts = _fontObfuscation(book, package);
    final origin = Uri(
      scheme: 'epub-local',
      host: host ?? 'reader-${++EpubWebChapter._nextId}',
    );
    final resources = <Uri, ({String name, String type})>{};
    Uri? page;
    for (final item in manifest) {
      final type = item.mediaType?.toLowerCase();
      final name = resolveEpubPath(package.path, item.href);
      final selected = item.id == target;
      if (selected && (page != null || type != 'application/xhtml+xml')) {
        throw const FormatException('Invalid EPUB web chapter');
      }
      if (name == null ||
          type == null ||
          name.contains('\\') ||
          name.contains(':')) {
        continue;
      }
      if (!selected &&
          !EpubWebChapter._media.contains(type) &&
          !EpubFontObfuscation.isSupportedFont(type)) {
        continue;
      }
      final url = origin.replace(pathSegments: name.split('/'));
      if (resources.containsKey(url)) {
        throw const FormatException('Ambiguous EPUB resource');
      }
      resources[url] = (name: name, type: type);
      if (selected) page = url;
    }
    if (page == null) throw const FormatException('EPUB chapter unavailable');
    var closed = false;
    EpubStyleResource? read(Uri url) {
      if (closed) throw StateError('EPUB web chapter closed');
      final resource = resources[url];
      if (resource == null) return null;
      final entry = book.epubArchive.findFile(resource.name);
      if (entry == null || !entry.isFile) return null;
      final bytes = _readBytes(entry);
      final mimeType = resource.type;
      if (url == page) {
        // 保留作者标题和内联样式。HTML 解析器序列化的结果按 HTML 发送。
        final (doc, _) = _passiveDocument(decodeMarkupText(bytes));
        for (final node in doc.querySelectorAll(
          'base, meta, link, frame, portal',
        )) {
          if (node.localName == 'meta' &&
              node.attributes['name']?.toLowerCase() == 'viewport') {
            continue;
          }
          if (node.localName == 'link' &&
              node.attributes['rel']?.toLowerCase() == 'stylesheet') {
            continue;
          }
          node.remove();
        }
        for (final node in doc.querySelectorAll('[ping]')) {
          node.attributes.remove('ping');
        }
        return (bytes: utf8.encode(doc.outerHtml), mimeType: 'text/html');
      }
      if (EpubFontObfuscation.isSupportedFont(mimeType)) {
        final font = fonts.decode(resource.name, bytes);
        validateFont(font);
        return (bytes: font, mimeType: mimeType);
      }
      return (bytes: bytes, mimeType: mimeType);
    }

    try {
      final fixed = epubUsesFixedLayout(
        book,
        resources[page]!.name,
        packageXml: package,
      );
      return await consume(EpubWebChapter._(page, fixed, read));
    } finally {
      closed = true;
    }
  });
}
