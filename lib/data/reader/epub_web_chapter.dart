part of 'epub_flow_converter.dart';

/// 单章资源只在回调内可读。宿主还须禁用书籍脚本、限制导航并执行内容安全策略。
class EpubWebChapter {
  EpubWebChapter._(
    this.location,
    this.isFixedLayout,
    this.links,
    this.media,
    this._images,
    this._readMedia,
    this._read,
  );

  final Uri location;
  final bool isFixedLayout;
  final List<FlowLinkTarget> links;
  final List<EpubMediaItem> media;
  final List<Uri> _images;
  int get imageCount => _images.length;

  OriginalResource? readImage(int index) {
    if (index < 0 || index >= imageCount) return null;
    final data = read(_images[index]);
    if (data == null || data.mimeType != 'image/svg+xml') return data;
    final svg = LocalSvgImage(data.bytes).prepare();
    return (bytes: svg.bytes, mimeType: data.mimeType);
  }

  final OriginalResource? Function(int) _readMedia;
  OriginalResource? readMedia(int index) => _readMedia(index);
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
    List<String?> chapterKeys = const [],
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
    final declarations = <String, String?>{};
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
      declarations[name] = declarations.containsKey(name) ? null : type;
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
    final links = <FlowLinkTarget>[];
    var closed = false;
    final images = <Uri>[];
    final media = <EpubMediaItem>[];
    final sources = <({String name, String type})?>[];
    OriginalResource? readMedia(int index) {
      if (closed || index < 0 || index >= sources.length) return null;
      final source = sources[index];
      if (source == null) return null;
      final entry = book.epubArchive.findFile(source.name);
      if (entry == null || !entry.isFile) return null;
      final bytes = _readBytes(entry);
      // 不把伪装成媒体的播放列表、HTML 或任意文件交给原生解码器。
      final valid = source.type == 'audio/mpeg'
          ? bytes.length >= 4 &&
                (ascii.decode(bytes.sublist(0, 3), allowInvalid: true) ==
                        'ID3' ||
                    (bytes[0] == 0xff && bytes[1] & 0xe0 == 0xe0))
          : bytes.length >= 12 &&
                ascii.decode(bytes.sublist(4, 8), allowInvalid: true) == 'ftyp';
      return valid ? (bytes: bytes, mimeType: source.type) : null;
    }

    final fixed = epubUsesFixedLayout(
      book,
      resources[page]!.name,
      packageXml: package,
    );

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
        var hasViewport = false;
        for (final node in doc.querySelectorAll(
          'base, meta, link, frame, portal',
        )) {
          if (node.localName == 'meta' &&
              node.attributes['name']?.toLowerCase() == 'viewport') {
            hasViewport = true;
            continue;
          }
          if (node.localName == 'link' &&
              node.attributes['rel']?.toLowerCase() == 'stylesheet') {
            continue;
          }
          node.remove();
        }
        // 无视口声明时 WKWebView 会按桌面宽度排版，再把整页缩到手机屏幕。
        if (!fixed && !hasViewport) {
          doc.head!.append(
            dom.Element.tag('meta')
              ..attributes['name'] = 'viewport'
              ..attributes['content'] = 'width=device-width, initial-scale=1',
          );
        }
        for (final node in doc.querySelectorAll('[ping]')) {
          node.attributes.remove('ping');
        }
        links.clear();
        _prepareOriginalLinks(doc, chapterKey, chapterKeys, links);
        media.clear();
        sources.clear();
        final elements = doc.querySelectorAll('audio, video');
        if (elements.isNotEmpty) {
          // 位置映射逐个读取正文文本节点。按钮文案用伪元素渲染，保留原有回退文字。
          doc.head?.append(
            dom.Element.tag('style')..text = 'a[data-fbooks-play]::before { content: attr(data-fbooks-play); }',
          );
        }
        for (final node in elements) {
          final video = node.localName == 'video';
          final label =
              (node.attributes['title'] ?? node.attributes['aria-label'] ?? '')
                  .trim();
          final refs = [
            ?node.attributes['src'],
            for (final child in node.children)
              if (child.localName == 'source') ?child.attributes['src'],
          ];
          ({String name, String type})? source;
          for (final ref in refs) {
            final uri = Uri.tryParse(ref);
            if (uri == null ||
                uri.hasQuery ||
                uri.hasFragment ||
                ref.contains('\\')) {
              continue;
            }
            final name = resolveEpubPath(resource.name, ref);
            if (name == null) continue;
            final type = declarations[name];
            if (type == null ||
                (video
                    ? type != 'video/mp4'
                    : type != 'audio/mpeg' && type != 'audio/mp4')) {
              continue;
            }
            if (book.epubArchive.findFile(name)?.isFile != true) continue;
            source = (name: name, type: type);
            break;
          }
          if (links.length >= EpubFlowConverter.maxEntries) {
            node.remove();
            continue;
          }
          final replacement = dom.Element.tag('a')
            ..attributes['href'] = '?fbooks-link=${links.length}'
            ..attributes['data-fbooks-play'] =
                '▶ ${label.isEmpty ? media.length + 1 : label} '
            ..attributes['aria-label'] = label.isEmpty
                ? '▶ ${media.length + 1}'
                : label
            ..text = node.text;
          if (node.id.isNotEmpty) replacement.id = node.id;
          node.replaceWith(replacement);
          links.add(
            FlowLinkTarget(chapterIndex: spineIndex, mediaIndex: media.length),
          );
          media.add((label: label, video: video, available: source != null));
          sources.add(source);
        }
        for (final node in doc.querySelectorAll('source, track')) {
          node.remove();
        }
        // 不给图片套链接，避免改变作者的子元素选择器、图文布局和原有链接。
        for (final node in doc.querySelectorAll(
          '[data-fbooks-theme], [data-fbooks-scale]',
        )) {
          node.attributes.remove('data-fbooks-theme');
          node.attributes.remove('data-fbooks-scale');
        }
        images.clear();
        for (final node in doc.querySelectorAll('[data-fbooks-image]')) {
          node.attributes.remove('data-fbooks-image');
        }
        for (final node in doc.querySelectorAll('img, svg image')) {
          if (images.length >= EpubFlowConverter.maxEntries) break;
          final ref = node.localName == 'img'
              ? node.attributes['src']
              : node.attributes['href'] ??
                    node.attributes.entries
                        .where((entry) => entry.key.toString() == 'xlink:href')
                        .firstOrNull
                        ?.value;
          if (ref == null ||
              ref.contains('\\') ||
              ref.contains('?') ||
              ref.contains('#')) {
            continue;
          }
          final name = resolveEpubPath(resource.name, ref);
          if (name == null ||
              declarations[name]?.startsWith('image/') != true) {
            continue;
          }
          final image = origin.replace(pathSegments: name.split('/'));
          if (!resources.containsKey(image) ||
              book.epubArchive.findFile(name)?.isFile != true) {
            continue;
          }
          node.attributes['data-fbooks-image'] = images.length.toString();
          images.add(image);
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
      return await consume(
        EpubWebChapter._(page, fixed, links, media, images, readMedia, read),
      );
    } finally {
      closed = true;
    }
  });
}

/// 原件路径随转换方式不同，以本次阅读会话的来源键为准，不把 spine 下标当作章节号。
void _prepareOriginalLinks(
  dom.Document doc,
  String? sourceKey,
  List<String?> keys,
  List<FlowLinkTarget> links,
) {
  // 多个目录项可能指向同一资源。重复键记为 null，禁止按出现顺序猜测。
  final paths = <String, int?>{};
  final exact = <String, int?>{};
  for (final (i, key) in keys.indexed) {
    if (key == null || !key.startsWith('epub:') || !key.contains('#')) continue;
    final path = key.substring(5, key.indexOf('#'));
    paths[path] = paths.containsKey(path) ? null : i;
    exact[key] = exact.containsKey(key) ? null : i;
  }
  final source = sourceKey?.split('#').first.substring(5);
  for (final node in doc.querySelectorAll('a[href], area[href]')) {
    final href = node.attributes.remove('href')?.trim();
    node.attributes.remove('target');
    node.attributes.remove('download');
    if (href == null || links.length >= EpubFlowConverter.maxEntries) continue;
    final uri = Uri.tryParse(href);
    if (uri == null || uri.hasQuery || uri.hasScheme || uri.hasAuthority) {
      continue;
    }
    final path = resolveEpubPath(source, href);
    if (path == null || !paths.containsKey(path)) continue;
    String? anchor;
    try {
      if (uri.fragment.isNotEmpty) anchor = Uri.decodeComponent(uri.fragment);
    } on FormatException {
      continue;
    }
    final target = 'epub:$path#${anchor ?? ''}';
    final index = exact.containsKey(target) ? exact[target] : paths[path];
    if (index == null) continue;
    final note =
        (node.attributes['epub:type'] ?? '')
            .split(RegExp(r'\s+'))
            .contains('noteref') ||
        node.attributes['role'] == 'doc-noteref' ||
        node.attributes['rel'] == 'footnote';
    if (note && anchor == null) continue;
    // 平台仅拦截当前主文档的显式点击。目标、锚点和脚注语义都留在应用内。
    node.attributes['href'] = '?fbooks-link=${links.length}';
    links.add(
      FlowLinkTarget(chapterIndex: index, anchor: anchor, isFootnote: note),
    );
  }
}
