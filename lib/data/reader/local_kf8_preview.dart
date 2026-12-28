import 'dart:convert';

import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/flow_original_offsets.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/reader/kf8_preview.dart';
import 'package:fbooks/data/fonts/font_validation.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/mobi_flow_book.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:html/dom.dart' as dom;

/// 仅使用 KF8 解析器生成的扁平文件名。WebView 请求不能触发磁盘读取。
class LocalKf8Preview
    implements Kf8Preview, EpubChapterImages, EpubChapterMedia {
  LocalKf8Preview._(
    this.location,
    this.chapterKey,
    this.revision,
    this.offsets,
    this._resources,
    this._links,
    this._images,
    this.media,
  );

  @override
  final Uri location;
  @override
  final String chapterKey;
  @override
  final String revision;
  @override
  final FlowOriginalOffsets? offsets;
  final Map<Uri, OriginalResource> _resources;
  final List<FlowLinkTarget> _links;
  final List<Uri> _images;
  @override
  final List<EpubMediaItem> media;
  EpubChapterMedia? mediaSource;
  void Function()? onClose;

  @override
  int get imageCount => _images.length;
  @override
  Future<OriginalResource?> readImage(int index) async =>
      index >= 0 && index < imageCount ? _resources[_images[index]] : null;

  @override
  Future<OriginalResource?> readMedia(int index, {int candidate = 0}) async =>
      mediaSource?.readMedia(index, candidate: candidate);

  @override
  bool get fixed => false;
  @override
  FlowLinkTarget? linkAt(int id) =>
      id >= 0 && id < _links.length ? _links[id] : null;
  @override
  Future<OriginalResource?> read(Uri url) async => _resources[url];
  @override
  Future<void> close() async {
    _resources.clear();
    _links.clear();
    _images.clear();
    mediaSource = null;
    onClose?.call();
    onClose = null;
  }

  static final _name = RegExp(r'^[a-zA-Z0-9_-]+\.[a-zA-Z0-9]+$');
  static final _cssUrl = RegExp(
    r'''url\(\s*["']?([a-zA-Z0-9_-]+\.[a-zA-Z0-9]+)["']?\s*\)''',
    caseSensitive: false,
  );

  static Future<LocalKf8Preview> open(
    MobiFlowBook book,
    int index,
    String? key,
    String host,
  ) async {
    final entry = book.embeddedChapter(index);
    if (!book.isKf8 ||
        !_name.hasMatch(entry.key) ||
        key != 'mobi:${entry.key}') {
      throw const FormatException('Invalid KF8 chapter');
    }
    if (entry.value.length > EpubFlowConverter.maxEntryBytes) {
      throw const FormatException('KF8 chapter too large');
    }
    final chapter = await book.chapter(index);
    if (chapter.sourceKey != key || chapter.index != index) {
      throw const FormatException('KF8 chapter changed');
    }
    final page = Uri(scheme: 'epub-local', host: host, path: '/${entry.key}');
    final doc = EpubFlowConverter().passiveDocument(entry.value);
    final links = <FlowLinkTarget>[];
    final images = <Uri>[];
    final media = book.chapterMedia(index);
    final players = indexFlowMedia(doc);
    final resources = <Uri, OriginalResource>{};
    var total = 0;
    void add(Uri url, OriginalResource resource) {
      total += resource.bytes.length;
      if (resource.bytes.length > EpubFlowConverter.maxEntryBytes ||
          total > EpubFlowConverter.maxArchiveBytes ||
          resources.length >= EpubFlowConverter.maxEntries) {
        throw const FormatException('KF8 preview budget exceeded');
      }
      resources[url] = resource;
    }

    bool allow(String? name, {bool imageOnly = false}) {
      if (name == null || !_name.hasMatch(name)) return false;
      final item = book.resources[name];
      if (item == null || item.bytes.isEmpty) return false;
      final type = switch (item.mimeType.toLowerCase()) {
        'png' => 'image/png',
        'jpeg' || 'jpg' => 'image/jpeg',
        'gif' => 'image/gif',
        'webp' => 'image/webp',
        'otf' => 'font/otf',
        'ttf' => 'font/ttf',
        _ => null,
      };
      if (type == null || (imageOnly && !type.startsWith('image/'))) {
        return false;
      }
      final url = page.resolve(name);
      if (resources.containsKey(url)) return true;
      if (type.startsWith('font/')) {
        try {
          validateFont(item.bytes);
        } on FormatException {
          return false;
        }
      }
      add(url, (bytes: item.bytes, mimeType: type));
      return true;
    }

    String styles(String css) => css.replaceAllMapped(
      _cssUrl,
      (match) => allow(match[1]) ? match[0]! : 'none',
    );

    for (final node in doc.querySelectorAll(
      'base,meta,frame,frameset,portal,form,input,button,textarea,select,source,track,template',
    )) {
      node.remove();
    }
    for (final player in players) {
      flattenOriginalMediaFallback(player);
    }
    // 仅取单张位图，避免把出版物提供的 SVG 或事件送入 WebView。
    for (final svg in doc.querySelectorAll('svg')) {
      final image = kf8CoverImage(svg);
      if (image == null) {
        svg.remove();
      } else {
        svg.replaceWith(image);
      }
    }
    doc.head!.append(
      dom.Element.tag('meta')
        ..attributes['name'] = 'viewport'
        ..attributes['content'] = 'width=device-width, initial-scale=1',
    );
    var hasAlternative = false;
    for (final node in doc.querySelectorAll('*')) {
      final attrs = node.attributes;
      final name = attrs['href'];
      attrs.removeWhere(
        (key, _) =>
            key.toString().toLowerCase().startsWith('data-fbooks-') ||
            const {
              'target',
              'href',
              'srcset',
              'ping',
              'action',
              'formaction',
              'poster',
              'background',
              'contenteditable',
              'srcdoc',
              'download',
            }.contains(key.toString().toLowerCase()),
      );
      if ((node.localName == 'a' || node.localName == 'area') &&
          name != null &&
          links.length < EpubFlowConverter.maxEntries) {
        final ref = name.trim();
        final uri = Uri.tryParse(ref);
        if (uri != null &&
            !uri.hasQuery &&
            !uri.hasScheme &&
            !uri.hasAuthority) {
          final target = book.link(entry.key, ref);
          if (target != null) {
            attrs['href'] = '?fbooks-link=${links.length}';
            links.add(target);
          }
        }
      }
      if (node.localName != 'img') {
        attrs.remove('src');
      } else if (!allow(attrs['src'], imageOnly: true)) {
        // 无源 img 会让 Apple 宿主拒绝整章。说明用伪元素显示，避免污染定位正文。
        final alt = attrs['alt'];
        if (alt == null || alt.trim().isEmpty) {
          node.remove();
        } else {
          hasAlternative = true;
          node.replaceWith(
            dom.Element.tag('span')
              ..attributes['role'] = 'img'
              ..attributes['aria-label'] = alt
              ..attributes['data-fbooks-missing'] = '',
          );
        }
        continue;
      }
      if (node.localName == 'img' &&
          images.length < EpubFlowConverter.maxEntries) {
        attrs['data-fbooks-image'] = images.length.toString();
        images.add(page.resolve(attrs['src']!));
      }
      if (node.localName == 'link') {
        final css = book.styles[name];
        if (attrs['rel']?.toLowerCase() != 'stylesheet' ||
            name == null ||
            !_name.hasMatch(name) ||
            css == null) {
          node.remove();
          continue;
        }
        attrs['href'] = name;
        final url = page.resolve(name);
        if (!resources.containsKey(url)) {
          add(url, (bytes: utf8.encode(styles(css)), mimeType: 'text/css'));
        }
      }
      if (node.localName == 'style') node.text = styles(node.text);
      if (attrs['style'] case final css?) attrs['style'] = styles(css);
    }
    // 与标准阅读共用记录编号。只把播放入口交给 WebView，媒体字节由会话按需读取。
    if (players.isNotEmpty) {
      doc.head!.append(
        dom.Element.tag('style')..text = 'a[data-fbooks-play]::before { content: attr(data-fbooks-play); }',
      );
    }
    for (final (id, node) in players.indexed) {
      if (players.length != media.length ||
          links.length >= EpubFlowConverter.maxEntries) {
        node.remove();
        continue;
      }
      final label = media[id].label.isEmpty ? '${id + 1}' : media[id].label;
      node.replaceWith(
        dom.Element.tag('a')
          ..attributes['href'] = '?fbooks-link=${links.length}'
          ..attributes['aria-label'] = '▶ $label'
          ..attributes['data-fbooks-play'] = '▶ $label '
          // 回退文字属于标准正文。只保留文本，不把作者的子标签移进播放链接。
          ..text = node.text,
      );
      links.add(FlowLinkTarget(chapterIndex: index, mediaIndex: id));
    }
    if (hasAlternative) {
      doc.head!.append(
        dom.Element.tag('style')..text = 'span[data-fbooks-missing]::before { content: attr(aria-label); }',
      );
    } else if (doc.body!.text.trim().isEmpty &&
        doc.body!.querySelector('img,a[data-fbooks-play]') == null) {
      throw const FormatException('Empty KF8 preview');
    }
    add(page, (bytes: utf8.encode(doc.outerHtml), mimeType: 'text/html'));
    return LocalKf8Preview._(
      page,
      key!,
      FlowTextIndex(chapter).revision,
      FlowOriginalOffsets.forViewport(chapter, doc.body!),
      resources,
      links,
      images,
      media,
    );
  }
}

/// Gutenberg 的 KF8 封面常用单个 SVG image 包装 JPEG。
/// 生成的新节点仍须通过当前章的图片授权，不能直接用于加载。
dom.Element? kf8CoverImage(dom.Element svg) {
  if (svg.localName != 'svg' || svg.children.length != 1) return null;
  final image = svg.children.single;
  if (image.localName != 'image' ||
      image.children.isNotEmpty ||
      image.attributes.containsKey('transform')) {
    return null;
  }
  final name =
      image.attributes['href'] ??
      image.attributes.entries
          .where((entry) => entry.key.toString() == 'xlink:href')
          .firstOrNull
          ?.value;
  if (name == null || !LocalKf8Preview._name.hasMatch(name)) return null;
  return dom.Element.tag('img')
    ..attributes['src'] = name
    ..attributes['style'] =
        'display:block;max-width:100%;max-height:100vh;margin:auto';
}
