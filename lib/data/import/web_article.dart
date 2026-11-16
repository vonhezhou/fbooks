import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:fbooks/data/reader/markup_document.dart';
import 'package:fbooks/data/reader/strict_codec.dart';
import 'package:fbooks/data/reader/mathml_formula.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

/// 剪藏只保留静态正文语义，资源路径由下载器改写为包内路径。
class WebArticle {
  WebArticle(this.document, this.images);

  final dom.Document document;
  final Map<Uri, List<dom.Element>> images;
}

WebArticle extractWebArticle(Uint8List bytes, Uri source, {String? charset}) {
  final String text;
  if (charset != null &&
      !charset.toLowerCase().startsWith('utf-16') &&
      !charset.toLowerCase().startsWith('utf-32') &&
      !(bytes.length >= 2 &&
          (bytes[0] == 0xff || bytes[0] == 0xfe || bytes[0] == 0xef))) {
    final codec = Charset.getByName(charset);
    if (codec == null) {
      throw const FormatException('Unsupported webpage encoding');
    }
    text = decodeLosslessly(codec, bytes);
  } else {
    text = decodeMarkupText(bytes);
  }
  final page = html.parse(text);
  final base =
      _httpUri(source, page.querySelector('base[href]')?.attributes['href']) ??
      source;
  final title = page
      .querySelector('meta[property="og:title"]')
      ?.attributes['content']
      ?.trim();
  final pageTitle = title?.isNotEmpty == true
      ? title!
      : page.querySelector('title')?.text.trim();
  final author = page
      .querySelector('meta[name="author"]')
      ?.attributes['content'];
  for (final element in page.querySelectorAll(
    'script, style, template, noscript, nav, footer, '
    'aside:not([role="doc-footnote"]):not([role="doc-endnotes"]):not([role="doc-endnote"]), form, '
    'button, input, select, textarea, iframe, object, embed, canvas, '
    '[hidden], [aria-hidden="true"], [role="navigation"], '
    '[role="banner"], [role="contentinfo"], [role="complementary"]',
  )) {
    element.remove();
  }
  final nuisance = RegExp(
    r'(^|[\s_\-])(advertisement|advert|ads|sidebar|comments|comment-list|related|recommendations|social|share-buttons|cookie-banner|footer)([\s_\-]|$)',
    caseSensitive: false,
  );
  for (final element in page.body!.querySelectorAll('*')) {
    if (element.localName?.endsWith('-footer') == true ||
        nuisance.hasMatch('${element.className} ${element.id}') ||
        RegExp(
          r'(display\s*:\s*none|visibility\s*:\s*hidden)',
          caseSensitive: false,
        ).hasMatch(element.attributes['style'] ?? '')) {
      element.remove();
    }
  }

  // 单次后序遍历累计文本量，避免对深层 DOM 重复提取整棵子树。
  dom.Element? selected;
  double best = 0;
  var nodes = 0;
  ({int text, int links, int blocks}) measure(dom.Node node, int depth) {
    if (++nodes > 50000 || depth > 256) {
      throw const FormatException('Webpage structure is too large');
    }
    if (node is dom.Text) {
      return (
        text: node.data.replaceAll(RegExp(r'\s+'), '').length,
        links: 0,
        blocks: 0,
      );
    }
    var length = 0;
    var links = 0;
    var blocks = 0;
    for (final child in node.nodes) {
      final value = measure(child, depth + 1);
      length += value.text;
      links += value.links;
      blocks += value.blocks;
    }
    if (node is dom.Element) {
      if (node.localName == 'a') links = length;
      if (node.localName == 'br') blocks++;
      if (const {'p', 'pre', 'blockquote', 'li'}.contains(node.localName) &&
          length >= 20) {
        blocks++;
      }
      if (const {
            'article',
            'main',
            'section',
            'div',
            'body',
            'td',
          }.contains(node.localName) ||
          node.attributes['itemprop'] == 'articleBody' ||
          node.attributes['role'] == 'main') {
        final density = length == 0 ? 1 : links / length;
        final semantic =
            node.attributes['itemprop'] == 'articleBody' ||
                node.localName == 'article'
            ? 1.5
            : node.localName == 'main' || node.attributes['role'] == 'main'
            ? 1.25
            : node.localName == 'body'
            ? 0.8
            : 1.0;
        final score = (length - links) * (1 - density) * semantic;
        if (length - links >= 40 &&
            blocks > 0 &&
            density < 0.5 &&
            score > best) {
          best = score;
          selected = node;
        }
      }
    }
    return (text: length, links: links, blocks: blocks);
  }

  measure(page.body!, 0);
  if (selected == null) {
    throw const FormatException(
      'No readable article found. The page may require login or JavaScript.',
    );
  }

  final document = html.parse(
    '<!doctype html><html><head></head><body></body></html>',
  );
  final article = dom.Element.tag('article');
  if (selected!.id.isNotEmpty) article.id = selected!.id;
  final images = <Uri, List<dom.Element>>{};
  void copy(dom.Node node, dom.Element parent) {
    if (node is dom.Text) {
      parent.nodes.add(dom.Text(node.data));
      return;
    }
    if (node is! dom.Element) return;
    final tag = node.localName!;
    if (isMathMlRoot(node)) {
      final formula = node.clone(true);
      if (tag.contains(':')) {
        formula.attributes['xmlns:${tag.split(':').first}'] =
            'http://www.w3.org/1998/Math/MathML';
      }
      for (final ignored in formula.querySelectorAll(
        'script, style, annotation, annotation-xml',
      )) {
        ignored.remove();
      }
      for (final element in [formula, ...formula.querySelectorAll('*')]) {
        element.attributes.removeWhere(
          (key, _) =>
              !const {
                'id',
                'alttext',
                'display',
                'displaystyle',
                'mathvariant',
                'open',
                'close',
                'separators',
                'accent',
                'accentunder',
                'linethickness',
                'notation',
              }.contains(key.toString()) &&
              !key.toString().startsWith('xmlns'),
        );
      }
      parent.append(formula);
      return;
    }
    if (tag == 'svg') {
      final image = dom.Element.tag('img');
      image.attributes['alt'] = node.querySelector('title')?.text ?? '';
      final uri = Uri.dataFromString(
        node.outerHtml,
        mimeType: 'image/svg+xml',
        encoding: utf8,
      );
      images.putIfAbsent(uri, () => []).add(image);
      parent.append(image);
      return;
    }
    if (tag == 'img') {
      // 常见延迟加载属性优先于占位 src，picture 的首个可用 source 作为回退。
      final picture = node.parent?.localName == 'picture' ? node.parent : null;
      final pictureSource = picture?.querySelectorAll('source[srcset]').where((
        source,
      ) {
        final type = source.attributes['type']?.trim().toLowerCase();
        return type == null ||
            const {
              'image/png',
              'image/jpeg',
              'image/gif',
              'image/webp',
              'image/bmp',
              'image/svg+xml',
            }.contains(type);
      }).firstOrNull;
      final sourceSet =
          node.attributes['data-srcset'] ??
          node.attributes['srcset'] ??
          pictureSource?.attributes['srcset'];
      final reference =
          node.attributes['data-src'] ??
          node.attributes['data-original'] ??
          _srcset(sourceSet) ??
          node.attributes['src'];
      final uri = reference?.startsWith('data:') == true
          ? Uri.tryParse(reference!)
          : _httpUri(base, reference);
      if (uri == null) {
        throw const FormatException(
          'An article image has no downloadable source',
        );
      }
      final image = dom.Element.tag('img');
      image.attributes['alt'] = node.attributes['alt'] ?? '';
      images.putIfAbsent(uri, () => []).add(image);
      parent.append(image);
      return;
    }
    final allowed = const {
      'h1',
      'h2',
      'h3',
      'h4',
      'h5',
      'h6',
      'p',
      'div',
      'section',
      'article',
      'aside',
      'blockquote',
      'pre',
      'code',
      'ul',
      'ol',
      'li',
      'dl',
      'dt',
      'dd',
      'strong',
      'b',
      'em',
      'i',
      'u',
      's',
      'del',
      'sup',
      'sub',
      'br',
      'hr',
      'span',
      'a',
      'figure',
      'figcaption',
      'table',
      'caption',
      'thead',
      'tbody',
      'tfoot',
      'tr',
      'th',
      'td',
    };
    final target = allowed.contains(tag) ? dom.Element.tag(tag) : parent;
    if (target != parent) {
      for (final attribute in const [
        'id',
        'name',
        'title',
        'colspan',
        'rowspan',
        'start',
        'role',
      ]) {
        if (node.attributes[attribute] case final value?) {
          target.attributes[attribute] = value;
        }
      }
      if (tag == 'a') {
        final href = node.attributes['href'];
        final uri = _httpUri(base, href);
        if (href?.startsWith('#') == true) {
          target.attributes['href'] = href!;
        } else if (uri != null) {
          target.attributes['href'] =
              uri.removeFragment() == source.removeFragment() && uri.hasFragment
              ? '#${uri.fragment}'
              : uri.toString();
        }
      }
      parent.append(target);
    }
    for (final child in node.nodes) {
      copy(child, target);
    }
  }

  for (final child in selected!.nodes) {
    copy(child, article);
  }
  final heading = article.querySelector('h1')?.text.trim();
  final resolvedTitle = heading?.isNotEmpty == true
      ? heading!
      : pageTitle ?? 'Web article';
  if (heading?.isNotEmpty != true) {
    article.nodes.insert(0, dom.Element.tag('h1')..text = resolvedTitle);
  }
  document.head!.append(
    dom.Element.tag('meta')..attributes['charset'] = 'utf-8',
  );
  document.head!.append(dom.Element.tag('title')..text = resolvedTitle);
  if (author?.trim().isNotEmpty == true) {
    document.head!.append(
      dom.Element.tag('meta')
        ..attributes.addAll({'name': 'author', 'content': author!.trim()}),
    );
  }
  document.body!.append(article);
  return WebArticle(document, images);
}

Uri? _httpUri(Uri base, String? reference) {
  if (reference == null || reference.trim().isEmpty) return null;
  try {
    final uri = base.resolve(reference.trim());
    if ((uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
      return null;
    }
    return uri.replace(userInfo: '').normalizePath();
  } on FormatException {
    return null;
  }
}

String? _srcset(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  if (value.trim().startsWith('data:')) return null;
  final candidates = value
      .split(',')
      .map((part) => part.trim().split(RegExp(r'\s+')))
      .where((parts) => parts.first.isNotEmpty)
      .toList();
  double weight(List<String> parts) => parts.length < 2
      ? 1
      : double.tryParse(parts[1].replaceAll(RegExp(r'[wx]$'), '')) ?? 1;
  candidates.sort((a, b) => weight(b).compareTo(weight(a)));
  return candidates.firstOrNull?.first;
}
