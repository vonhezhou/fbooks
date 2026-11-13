import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:charset/charset.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/reader/archive_text_decoder.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/data/reader/strict_codec.dart';
import 'package:html/dom.dart' as dom;
import 'package:xml/xml.dart';

Future<HtmlFlowBook> openFb2FlowBook(String filePath) async =>
    parseFb2ForFlow(await File(filePath).readAsBytes());

HtmlFlowBook parseFb2ForFlow(Uint8List bytes) {
  if (bytes.length >= 4 && bytes[0] == 0x50 && bytes[1] == 0x4b) {
    final archive = ZipDecoder().decodeBytes(bytes, verify: true);
    try {
      final books = archive.files
          .where(
            (file) =>
                file.isFile &&
                !file.isSymbolicLink &&
                file.name.toLowerCase().endsWith('.fb2'),
          )
          .toList();
      if (books.length != 1) {
        throw const FormatException(
          'FB2 ZIP must contain one unambiguous book',
        );
      }
      bytes = Uint8List.fromList(books.single.content);
    } finally {
      archive.clear();
    }
  }
  final document = XmlDocument.parse(_decodeXml(bytes));
  if (document.rootElement.name.local != 'FictionBook') {
    throw const FormatException('Not a FictionBook document');
  }
  return _Fb2Parser(document.rootElement).parse();
}

String _decodeXml(Uint8List bytes) {
  if (bytes.length >= 2 &&
      (bytes[0] == 0xff ||
          bytes[0] == 0xfe ||
          bytes[0] == 0 ||
          bytes[1] == 0 ||
          bytes.length >= 3 &&
              bytes[0] == 0xef &&
              bytes[1] == 0xbb &&
              bytes[2] == 0xbf)) {
    final text = ArchiveTextDecoder.decodeText(bytes);
    if (text == null) throw const FormatException('Invalid XML Unicode data');
    return text;
  }
  final prefix = latin1.decode(bytes.take(256).toList());
  final declared = RegExp(
    r'''^\s*<\?xml\s+[^?]*encoding\s*=\s*["']([^"']+)["']''',
    caseSensitive: false,
  ).firstMatch(prefix)?.group(1);
  final codec = declared == null ? utf8 : Charset.getByName(declared);
  if (codec == null ||
      declared?.toLowerCase().startsWith('utf-16') == true ||
      declared?.toLowerCase().startsWith('utf-32') == true) {
    throw const FormatException('Unsupported or inconsistent XML encoding');
  }
  return decodeLosslessly(codec, bytes);
}

Iterable<XmlElement> _children(XmlElement parent, String name) => parent
    .children
    .whereType<XmlElement>()
    .where((child) => child.name.local == name);

String? _text(XmlElement? parent, String name) {
  if (parent == null) return null;
  final value = _children(parent, name).firstOrNull?.innerText.trim();
  return value?.isEmpty == true ? null : value;
}

String? _href(XmlElement element) => element.attributes
    .where((attribute) => attribute.name.local == 'href')
    .firstOrNull
    ?.value;

String? _fragment(String? reference) {
  if (reference == null || !reference.startsWith('#')) return null;
  try {
    final uri = Uri.tryParse(reference);
    return uri == null ? null : Uri.decodeComponent(uri.fragment);
  } on FormatException {
    return null;
  }
}

typedef _Fb2Chapter = ({String path, List<XmlNode> nodes});

class _Fb2Parser {
  _Fb2Parser(this.root);
  final XmlElement root;
  final _chapters = <_Fb2Chapter>[];
  final _locations = <String, List<String>>{};
  final _sectionIds = <XmlElement, String>{};
  final _images = <String, String>{};
  final _resources = <String, EpubStyleResource>{};
  final _navigation = <({String title, String reference})>[];

  HtmlFlowBook parse() {
    final bodies = _children(root, 'body').toList();
    if (bodies.isEmpty) throw const FormatException('FB2 has no body');
    final ids = <String, int>{};
    for (final element in root.descendants.whereType<XmlElement>()) {
      final id = element.getAttribute('id');
      if (id != null) ids.update(id, (count) => count + 1, ifAbsent: () => 1);
    }
    for (final (bodyIndex, body) in bodies.indexed) {
      final pending = <XmlNode>[];
      var part = 0;
      void add(List<XmlNode> nodes) {
        if (!nodes.any(
          (node) => node is XmlElement || node.value?.trim().isNotEmpty == true,
        )) {
          return;
        }
        final section = nodes.length == 1 && nodes.single is XmlElement
            ? nodes.single as XmlElement
            : null;
        final id = section?.getAttribute('id');
        final path = id != null && ids[id] == 1
            ? 'id-${base64Url.encode(utf8.encode(id)).replaceAll('=', '')}.html'
            : 'body-$bodyIndex-part-${part++}.html';
        _chapters.add((path: path, nodes: List.of(nodes)));
      }

      for (final node in body.children) {
        if (node is XmlElement && node.name.local == 'section') {
          add(pending);
          pending.clear();
          add([node]);
        } else {
          pending.add(node);
        }
      }
      add(pending);
    }
    var generated = 0;
    for (final chapter in _chapters) {
      void index(XmlNode node, int depth) {
        if (depth > 128) throw const FormatException('FB2 nesting is too deep');
        if (node is! XmlElement) return;
        var id = node.getAttribute('id');
        if (node.name.local == 'section') {
          if (id == null || id.isEmpty) {
            do {
              id = 'fbooks-section-${generated++}';
            } while (ids.containsKey(id));
            ids[id] = 1;
          }
          _sectionIds[node] = id;
        }
        if (id != null && id.isNotEmpty) {
          (_locations[id] ??= []).add(chapter.path);
        }
        for (final child in node.children) {
          index(child, depth + 1);
        }
      }

      for (final node in chapter.nodes) {
        index(node, 0);
      }
    }
    _readImages();
    final styles = _children(
      root,
      'stylesheet',
    ).map((element) => element.innerText).join('\n');
    final files = <MapEntry<String, String>>[];
    for (final chapter in _chapters) {
      final document = dom.Document.html('');
      if (styles.isNotEmpty) {
        document.head!.append(dom.Element.tag('style')..text = styles);
      }
      for (final node in chapter.nodes) {
        document.body!.nodes.addAll(_render(node, chapter.path, 0));
      }
      files.add(MapEntry(chapter.path, document.outerHtml));
    }
    return HtmlFlowBook(
      formatKey: 'fb2',
      files: files,
      inspection: _inspection(),
      resources: _resources,
      navigation: _navigation,
    );
  }

  void _readImages() {
    for (final binary in _children(root, 'binary')) {
      final id = binary.getAttribute('id');
      final mime = binary.getAttribute('content-type')?.toLowerCase();
      if (id == null ||
          _images.containsKey(id) ||
          !const {
            'image/png',
            'image/jpeg',
            'image/gif',
            'image/webp',
            'image/bmp',
          }.contains(mime)) {
        continue;
      }
      try {
        final bytes = base64.decode(
          binary.innerText.replaceAll(RegExp(r'\s+'), ''),
        );
        final path = 'binary-${_resources.length}';
        _images[id] = path;
        _resources[path] = (bytes: bytes, mimeType: mime!);
      } on FormatException {
        // 损坏的可选图片使用阅读器占位，保留可用正文。
      }
    }
  }

  String? _reference(String? value) {
    final fragment = _fragment(value);
    if (fragment == null) return null;
    final paths = _locations[fragment];
    if (paths == null || paths.length != 1) return null;
    return '${paths.single}#${Uri.encodeComponent(fragment)}';
  }

  List<dom.Node> _render(
    XmlNode node,
    String path,
    int depth, {
    bool titleContent = false,
  }) {
    if (node is XmlText || node is XmlCDATA) {
      return [dom.Text(node.value ?? '')];
    }
    if (node is! XmlElement) return [];
    final tag = node.name.local;
    if (const {
      'binary',
      'stylesheet',
      'description',
      'script',
      'template',
    }.contains(tag)) {
      return [];
    }
    final section = tag == 'section';
    final headingDepth = section ? depth + 1 : depth;
    final element = dom.Element.tag(switch (tag) {
      'title' => 'h${headingDepth.clamp(1, 6)}',
      'subtitle' => 'h3',
      'emphasis' => 'em',
      'strikethrough' => 's',
      'style' => 'span',
      'cite' || 'epigraph' => 'blockquote',
      'image' => 'img',
      'empty-line' => 'br',
      'v' || 'text-author' => 'p',
      'poem' || 'stanza' => 'div',
      'p' => titleContent ? 'span' : 'p',
      'section' ||
      'a' ||
      'strong' ||
      'sup' ||
      'sub' ||
      'code' ||
      'table' ||
      'tr' ||
      'td' ||
      'th' => tag,
      _ => 'span',
    });
    final id = _sectionIds[node] ?? node.getAttribute('id');
    if (id != null) element.id = id;
    if (section && id != null) {
      final title = _text(node, 'title');
      if (title != null) {
        _navigation.add((
          title: title,
          reference: '$path#${Uri.encodeComponent(id)}',
        ));
      }
    }
    if (tag == 'style') {
      element.attributes['class'] = node.getAttribute('name') ?? '';
    }
    if (tag == 'a') {
      final target = _reference(_href(node));
      if (target != null) element.attributes['href'] = target;
      if (node.getAttribute('type') == 'note') {
        element.attributes['role'] = 'doc-noteref';
      }
    }
    if (tag == 'image') {
      final source = _images[_fragment(_href(node))];
      if (source != null) element.attributes['src'] = source;
      element.attributes['alt'] = node.getAttribute('alt') ?? '';
    } else {
      for (final child in node.children) {
        if (tag == 'title' &&
            child is XmlElement &&
            child.name.local == 'p' &&
            element.nodes.isNotEmpty) {
          element.append(dom.Element.tag('br'));
        }
        element.nodes.addAll(
          _render(child, path, headingDepth, titleContent: tag == 'title'),
        );
      }
    }
    return [element];
  }

  PublicationInspection _inspection() {
    final description = _children(root, 'description').firstOrNull;
    final info = description == null
        ? null
        : _children(description, 'title-info').firstOrNull;
    final authors = <String>[];
    for (final author
        in info == null ? <XmlElement>[] : _children(info, 'author')) {
      final name = [
        'first-name',
        'middle-name',
        'last-name',
      ].map((key) => _text(author, key)).whereType<String>().join(' ');
      final resolved = name.isEmpty ? _text(author, 'nickname') : name;
      if (resolved != null) authors.add(resolved);
    }
    final cover = info == null
        ? null
        : _children(info, 'coverpage').firstOrNull;
    final image = cover == null ? null : _children(cover, 'image').firstOrNull;
    final imageId = image == null ? null : _fragment(_href(image));
    final resource = _resources[_images[imageId]];
    final date = info == null ? null : _children(info, 'date').firstOrNull;
    return PublicationInspection(
      metadata: PublicationMetadataPatch(
        title: _text(info, 'book-title'),
        authors: authors.isEmpty ? null : authors,
        description: _text(info, 'annotation'),
        publishedAt: DateTime.tryParse(
          date?.getAttribute('value') ?? date?.innerText ?? '',
        ),
        tags: info == null
            ? null
            : _children(info, 'genre')
                  .map((genre) => genre.innerText.trim())
                  .where((v) => v.isNotEmpty)
                  .toList(),
      ),
      cover: resource == null
          ? null
          : CoverPayload(
              fileName: 'fb2-cover',
              bytes: resource.bytes,
              mediaType: resource.mimeType,
            ),
    );
  }
}
