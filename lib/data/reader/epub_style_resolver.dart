import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_counter_registry.dart';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_font_family_value.dart';
import 'package:fbooks/application/reader/flow_css_font_source_value.dart';
import 'package:fbooks/application/reader/flow_css_media.dart';
import 'package:csslib/visitor.dart';
import 'package:fbooks/data/fonts/font_validation.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:html/dom.dart' as dom;
import 'package:logging/logging.dart';

final _logger = Logger('reader.epub_styles');

typedef EpubStyleResource = ({Uint8List bytes, String mimeType});

class EpubStyleResolver {
  EpubStyleResolver({
    required this.readCss,
    required this.readResource,
    this.resolvePath = resolveEpubPath,
  });
  final String? Function(String?, String?) resolvePath;
  final Future<String?> Function(String path) readCss;
  final Future<EpubStyleResource?> Function(String path) readResource;

  static const maxCssBytes = 1024 * 1024;
  static const maxImportDepth = 16;
  int _cssBytes = 0;
  final _faces = <String, Map<String, Uint8List>>{};

  Future<List<FlowEmbeddedFont>> resolve(
    dom.Document document,
    String sourcePath,
  ) async {
    final outputs = <(StyleSheet, void Function(String))>[];
    for (final element in document.querySelectorAll('style, link[rel]')) {
      final isLink = element.localName == 'link';
      if (isLink &&
          !element.attributes['rel']!
              .toLowerCase()
              .split(RegExp(r'\s+'))
              .contains('stylesheet')) {
        continue;
      }
      if (!flowCssMediaApplies(element.attributes['media'] ?? '')) {
        element.remove();
        continue;
      }
      var origin = sourcePath;
      String? source = element.text;
      if (isLink) {
        final target = resolvePath(sourcePath, element.attributes['href']);
        source = target == null ? null : await _optional(() => readCss(target));
        if (target != null) origin = target;
      }
      if (source == null) {
        element.remove();
        continue;
      }
      final style = isLink ? dom.Element.tag('style') : element;
      if (isLink) element.replaceWith(style);
      final sheet = await _expand(source, origin, {origin}, 0);
      outputs.add((
        sheet,
        (value) => style.text = value.replaceAll('<', r'\3c '),
      ));
    }
    for (final element in document.querySelectorAll('[style]')) {
      final sheet = await _expand(
        'x{${element.attributes['style']}}',
        sourcePath,
        {sourcePath},
        0,
      );
      outputs.add((
        sheet,
        (value) {
          final from = value.indexOf('{');
          final end = value.lastIndexOf('}');
          element.attributes['style'] = from >= 0 && end > from
              ? value.substring(from + 1, end)
              : '';
        },
      ));
    }
    final fonts = <FlowEmbeddedFont>[];
    final families = <String, String>{};
    for (final entry in _faces.entries) {
      final hashes = entry.value.keys.toList()..sort();
      final id = sha256.convert(utf8.encode(hashes.join(':'))).toString();
      final family = 'FbooksEpub_$id';
      families[entry.key] = family;
      fonts.add(
        FlowEmbeddedFont(
          family: family,
          faces: [for (final hash in hashes) entry.value[hash]!],
        ),
      );
    }
    for (final (sheet, write) in outputs) {
      sheet.visit(_FontFamilyRewriter(families));
      final printer = FlowCssPrinter()..visitTree(sheet, pretty: true);
      write(printer.toString());
    }
    return fonts;
  }

  Future<StyleSheet> _expand(
    String source,
    String origin,
    Set<String> stack,
    int depth,
  ) async {
    _cssBytes += utf8.encode(source).length;
    if (_cssBytes > maxCssBytes || depth > maxImportDepth) {
      return StyleSheet([], null);
    }
    StyleSheet sheet;
    try {
      sheet = parseFlowCssStyleSheet(source);
    } catch (_) {
      _logger.warning('EPUB stylesheet invalid; using fallback.');
      return StyleSheet([], null);
    }
    final nodes = <TreeNode>[];
    for (final node in flowCssScreenRules(sheet.topLevels)) {
      if (node is ImportDirective) {
        final applies =
            node.mediaQueries.isEmpty ||
            node.mediaQueries.any(flowCssMediaQueryApplies);
        final target = resolvePath(origin, node.import);
        if (!applies ||
            target == null ||
            stack.contains(target) ||
            depth >= maxImportDepth ||
            _cssBytes >= maxCssBytes) {
          continue;
        }
        final imported = await _optional(() => readCss(target));
        if (imported != null) {
          nodes.addAll(
            (await _expand(imported, target, {
              ...stack,
              target,
            }, depth + 1)).topLevels,
          );
        }
      } else if (node is FontFaceDirective) {
        await _readFontFace(node, origin);
      } else if (node is FlowCssCounterStyleRule) {
        final images = flowCssCounterImageDeclarations(node);
        if (images == null) continue;
        node.declarationGroup.declarations.removeWhere((declaration) {
          if (declaration is! Declaration) return true;
          final urls = _UrlCollector();
          declaration.expression?.visit(urls);
          return urls.urls.isNotEmpty && !images.contains(declaration);
        });
        await _resolveUrls(node, origin, preserveMissingImages: true);
        nodes.add(node);
      } else if (node is RuleSet) {
        await _resolveUrls(node, origin);
        nodes.add(node);
      }
    }
    sheet.topLevels
      ..clear()
      ..addAll(nodes);
    return sheet;
  }

  Future<void> _readFontFace(FontFaceDirective node, String origin) async {
    final collector = _DeclarationCollector();
    node.visit(collector);
    String? family;
    List<FlowCssFontSource>? sources;
    for (final declaration in collector.declarations) {
      switch (declaration.property.toLowerCase()) {
        case 'font-family':
          final candidate = _familyName(_print(declaration.expression));
          if (candidate != null) family = candidate;
        case 'src':
          final candidate = parseFlowCssFontSources(declaration.expression);
          if (candidate != null) sources = candidate;
      }
    }
    if (family == null || sources == null) return;
    for (final source in sources) {
      // 包内只读取完整字体，不能向服务器请求缺失字形。
      if (source.incremental) continue;
      // 仅 SFNT 的 TrueType／OpenType 容器可用；未知格式不读包内字节。
      // 声明语法仍有效，不能因此复活被覆盖的旧 src。
      if (source.format != null &&
          !const {'truetype', 'opentype'}.contains(source.format)) {
        continue;
      }
      final target = resolvePath(origin, source.reference);
      if (target == null) continue;
      final resource = await _optional(() => readResource(target));
      if (resource == null) continue;
      try {
        validateFont(resource.bytes);
      } on FormatException {
        continue;
      }
      final hash = sha256.convert(resource.bytes).toString();
      (_faces[family] ??= {})[hash] = resource.bytes;
      break;
    }
  }

  Future<void> _resolveUrls(
    RuleSet rule,
    String origin, {
    bool preserveMissingImages = false,
  }) async {
    final collector = _DeclarationCollector();
    rule.visit(collector);
    final invalid = <Declaration>{};
    for (final declaration in collector.declarations) {
      final urls = _UrlCollector();
      declaration.expression?.visit(urls);
      for (final url in urls.urls) {
        final target = resolvePath(origin, url.text);
        final resource = target == null
            ? null
            : await _optional(() => readResource(target));
        if (resource == null ||
            !const {
              'image/png',
              'image/jpeg',
              'image/gif',
              'image/webp',
              'image/bmp',
            }.contains(resource.mimeType.toLowerCase())) {
          if (preserveMissingImages) {
            // 保留获胜声明的图像身份；资源失败不能复活更早的 symbols。
            url.text = 'data:,';
            url.value = url.text;
          } else {
            invalid.add(declaration);
          }
          continue;
        }
        url.text =
            'data:${resource.mimeType};base64,${base64Encode(resource.bytes)}';
        url.value = url.text;
      }
    }
    rule.visit(_RemoveDeclarations(invalid));
  }
}

String _print(TreeNode? node) {
  final printer = FlowCssPrinter();
  node?.visit(printer);
  return printer.toString();
}

String? _familyName(String value) =>
    parseFlowCssNamedFontFamily(value)?.toLowerCase();

class _DeclarationCollector extends Visitor {
  final declarations = <Declaration>[];
  @override
  void visitDeclaration(Declaration node) {
    declarations.add(node);
    super.visitDeclaration(node);
  }
}

class _UrlCollector extends Visitor {
  final urls = <UriTerm>[];
  @override
  void visitUriTerm(UriTerm node) => urls.add(node);
}

class _RemoveDeclarations extends Visitor {
  _RemoveDeclarations(this.invalid);
  final Set<Declaration> invalid;
  @override
  void visitDeclarationGroup(DeclarationGroup node) {
    node.declarations.removeWhere(invalid.contains);
    super.visitDeclarationGroup(node);
  }
}

class _FontFamilyRewriter extends Visitor {
  _FontFamilyRewriter(this.families);
  final Map<String, String> families;
  @override
  void visitDeclaration(Declaration node) {
    final expression = node.expression;
    if (expression is! Expressions) return;
    var start = 0;
    if (node.property.toLowerCase() == 'font') {
      final size = expression.expressions.indexWhere(
        (term) =>
            term is UnitTerm ||
            term is LiteralTerm &&
                const {
                  'xx-small',
                  'x-small',
                  'small',
                  'medium',
                  'large',
                  'x-large',
                  'xx-large',
                  'smaller',
                  'larger',
                }.contains(term.text),
      );
      if (size < 0) return;
      start = size + 1;
      if (start < expression.expressions.length &&
          expression.expressions[start] is OperatorSlash) {
        start += 2;
      }
    } else if (node.property.toLowerCase() != 'font-family') {
      return;
    }
    if (start >= expression.expressions.length) return;
    final rewritten = <Expression>[];
    final group = <Expression>[];
    void appendGroup() {
      final family = families[_familyName(group.map(_print).join(' '))];
      rewritten.addAll(
        family == null ? group : [LiteralTerm(family, family, expression.span)],
      );
      group.clear();
    }

    for (final term in expression.expressions.skip(start)) {
      if (term is OperatorComma) {
        appendGroup();
        rewritten.add(term);
      } else {
        group.add(term);
      }
    }
    appendGroup();
    expression.expressions.replaceRange(
      start,
      expression.expressions.length,
      rewritten,
    );
  }
}

Future<T?> _optional<T>(Future<T?> Function() read) async {
  try {
    return await read();
  } catch (_) {
    _logger.warning('EPUB package style resource unavailable; using fallback.');
    return null;
  }
}
