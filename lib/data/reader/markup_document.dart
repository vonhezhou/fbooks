import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/reader/archive_text_decoder.dart';
import 'package:fbooks/data/reader/strict_codec.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:markdown/markdown.dart' as markdown;
import 'package:path/path.dart' as path;

bool isMarkdownPath(String value) => const {
  '.md',
  '.markdown',
}.contains(path.posix.extension(value).toLowerCase());
bool isMarkupPath(String value) =>
    isMarkdownPath(value) ||
    const {'.html', '.htm'}.contains(path.posix.extension(value).toLowerCase());

/// 包内路径以选定目录为根。绝对 URI 和目录外引用不参与本地资源读取。
String? resolveDocumentPath(String? source, String? reference) {
  if (source == null || reference == null || reference.contains('\\')) {
    return null;
  }
  final uri = Uri.tryParse(reference);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  try {
    final value = Uri.decodeComponent(uri.path);
    if (value.contains('\\') || value.contains('\x00')) return null;
    final target = path.posix.normalize(
      value.isEmpty
          ? source
          : value.startsWith('/')
          ? value.substring(1)
          : path.posix.join(path.posix.dirname(source), value),
    );
    if (target == '..' ||
        target.startsWith('../') ||
        path.posix.isAbsolute(target)) {
      return null;
    }
    return target;
  } on FormatException {
    return null;
  }
}

String decodeMarkupText(Uint8List bytes, {bool declarations = true}) {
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
    if (text == null) {
      throw const FormatException('Invalid document Unicode data');
    }
    return text;
  }
  final prefix = latin1.decode(bytes.take(2048).toList());
  String? declared;
  if (declarations) {
    declared = RegExp(
      r'''^\s*(?:<\?xml\b[^?]*encoding\s*=\s*|@charset\s+)["']([^"']+)["']''',
      caseSensitive: false,
    ).firstMatch(prefix)?.group(1);
    final meta = html
        .parse(prefix)
        .querySelectorAll('meta')
        .where(
          (element) =>
              element.attributes.containsKey('charset') ||
              element.attributes['http-equiv']?.toLowerCase() == 'content-type',
        )
        .firstOrNull;
    declared ??=
        meta?.attributes['charset'] ??
        RegExp(
          r'charset\s*=\s*([^;\s]+)',
          caseSensitive: false,
        ).firstMatch(meta?.attributes['content'] ?? '')?.group(1);
    declared = declared?.trim();
  }
  final codec = declared == null ? utf8 : Charset.getByName(declared);
  if (codec == null ||
      declared?.toLowerCase().startsWith('utf-16') == true ||
      declared?.toLowerCase().startsWith('utf-32') == true) {
    throw const FormatException(
      'Unsupported or inconsistent document encoding',
    );
  }
  return decodeLosslessly(codec, bytes);
}

class MarkupDocument {
  MarkupDocument(String source, {required bool isMarkdown})
    : document = html.parse(
        isMarkdown
            ? markdown.markdownToHtml(
                source,
                extensionSet: markdown.ExtensionSet.gitHubFlavored,
              )
            : source,
      ) {
    for (final ignored in document.querySelectorAll('script, template')) {
      ignored.remove();
    }
    final usedIds = document
        .querySelectorAll('[id]')
        .map((element) => element.id)
        .where((id) => id.isNotEmpty)
        .toSet();
    for (final heading in document.body!.querySelectorAll(
      'h1, h2, h3, h4, h5, h6',
    )) {
      final title = heading.text.trim();
      if (title.isEmpty) continue;
      if (heading.id.isEmpty) {
        final slug = title
            .toLowerCase()
            .replaceAll(RegExp(r'[^\p{L}\p{N}_\-\s]', unicode: true), '')
            .trim()
            .replaceAll(RegExp(r'\s+'), '-');
        final base = slug.isEmpty ? 'section' : slug;
        var id = base;
        var suffix = 1;
        while (usedIds.contains(id)) {
          id = '$base-${suffix++}';
        }
        heading.id = id;
        usedIds.add(id);
      }
      headings.add((title: title, anchor: heading.id));
    }
    for (final input in document.querySelectorAll(
      'li input[type="checkbox"]',
    )) {
      input.replaceWith(
        dom.Text(input.attributes.containsKey('checked') ? '[x] ' : '[ ] '),
      );
    }
    for (final reference in document.querySelectorAll('sup.footnote-ref > a')) {
      reference.attributes['role'] = 'doc-noteref';
    }
  }
  final dom.Document document;
  final headings = <({String title, String anchor})>[];

  PublicationInspection get inspection {
    final title = document.querySelector('title')?.text.trim();
    final author = document
        .querySelector('meta[name="author"]')
        ?.attributes['content']
        ?.trim();
    return PublicationInspection(
      metadata: PublicationMetadataPatch(
        title: title?.isNotEmpty == true ? title : headings.firstOrNull?.title,
        authors: author?.isNotEmpty == true ? [author!] : null,
      ),
    );
  }
}
