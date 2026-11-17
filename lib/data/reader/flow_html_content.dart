import 'dart:convert';
import 'dart:typed_data';

import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/application/reader/flow_formula_codec.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/data/reader/local_svg_image.dart';
import 'package:fbooks/data/reader/mathml_formula.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

/// 清洗后的语义正文及其规范坐标中的锚点。重复锚点保留全部候选。
class FlowHtmlContent {
  const FlowHtmlContent({
    required this.blocks,
    required this.anchors,
    this.layoutFeatures = const {},
  });
  final List<FlowBlock> blocks;
  final Set<FlowLayoutFeature> layoutFeatures;
  final Map<String, List<int>> anchors;
  String get text => flowBlocksText(blocks);
}

FlowHtmlContent parseFlowHtml(
  String source, {
  FlowLinkTarget? Function(String reference)? resolveLink,
  Uint8List? Function(String reference)? resolveImage,
  bool includeImages = true,
}) {
  final document = html.parse(source);
  return _FlowHtmlParser(
    document,
    resolveLink,
    resolveImage,
    includeImages,
  ).parse();
}

const _ignored = {
  'head',
  'title',
  'meta',
  'link',
  'style',
  'script',
  'template',
};
const _blockTags = {
  'body',
  'p',
  'div',
  'section',
  'article',
  'main',
  'header',
  'footer',
  'aside',
  'blockquote',
  'pre',
  'li',
  'dt',
  'dd',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
};
const _cssProperties = {
  'font-family',
  'font-weight',
  'font-style',
  'text-decoration',
  'text-align',
  'direction',
  'white-space',
  'writing-mode',
};
final _htmlWhitespace = RegExp(r'[\t\r\n\f ]+');

class _TextContext {
  _TextContext({
    required this.kind,
    required this.properties,
    this.headingLevel = 1,
    this.depth = 0,
    this.marker,
  });
  final FlowBlockKind kind;
  final Map<String, String> properties;
  final int headingLevel;
  final int depth;
  final _Marker? marker;
}

class _Marker {
  _Marker(this.text);
  final String text;
  bool used = false;
}

class _TextPart {
  _TextPart(this.context, this.marker);
  final _TextContext context;
  final String? marker;
  final runs = <FlowInline>[];
}

class _ListContext {
  _ListContext(this.ordered, this.next, this.step);
  final bool ordered;
  int next;
  final int step;
}

class _FlowHtmlParser {
  _FlowHtmlParser(
    this.document,
    this.resolveLink,
    this.resolveImage,
    this.includeImages,
  );
  final bool includeImages;
  final dom.Document document;
  final FlowLinkTarget? Function(String)? resolveLink;
  final Uint8List? Function(String)? resolveImage;
  final _blocks = <FlowBlock>[];
  final _anchors = <String, List<int>>{};
  final _lists = <_ListContext>[];
  final _recorded = <dom.Element>{};
  late final _styles = _collectStyles(document);
  _TextPart? _part;
  int _offset = 0;

  FlowHtmlContent parse() {
    final body = document.body;
    if (body != null) {
      _visit(
        body,
        const {},
        _TextContext(kind: FlowBlockKind.paragraph, properties: const {}),
      );
    }
    _flush();
    return FlowHtmlContent(
      blocks: List.unmodifiable(_blocks),
      layoutFeatures: _layoutFeatures(document, _styles),
      anchors: Map.unmodifiable({
        for (final entry in _anchors.entries)
          entry.key: List<int>.unmodifiable(entry.value),
      }),
    );
  }

  void _record(dom.Element element) {
    if (!_recorded.add(element)) return;
    final names = {
      element.attributes['id'],
      if (element.localName == 'a') element.attributes['name'],
    }..removeWhere((name) => name == null || name.isEmpty);
    for (final name in names) {
      (_anchors[name!] ??= []).add(_offset);
    }
  }

  Map<String, String> _properties(
    dom.Element element,
    Map<String, String> parent,
  ) {
    final tag = element.localName;
    final properties = <String, String>{
      ...parent,
      if (const {'b', 'strong', 'th'}.contains(tag)) 'font-weight': 'bold',
      if (const {'i', 'em', 'cite'}.contains(tag)) 'font-style': 'italic',
      if (tag == 'u')
        'text-decoration': '${parent['text-decoration'] ?? ''} underline',
      if (const {'s', 'del', 'strike'}.contains(tag))
        'text-decoration': '${parent['text-decoration'] ?? ''} line-through',
      if (const {'code', 'pre', 'kbd', 'samp', 'tt'}.contains(tag))
        'font-family': 'monospace',
      if (tag == 'pre') 'white-space': 'pre',
      if (tag == 'sup' || tag == 'sub') '_script': tag!,
      'text-align': ?element.attributes['align'],
      'direction': ?element.attributes['dir'],
      ...?_styles[element]?.map((key, value) => MapEntry(key, value.value)),
      if (tag == 'a' && element.attributes['href'] != null)
        '_href': element.attributes['href']!,
      if (tag == 'a' &&
          (element.attributes['epub:type'] == 'noteref' ||
              element.attributes['role'] == 'doc-noteref' ||
              element.attributes['rel'] == 'footnote'))
        '_note': '1',
    };
    for (final key in _cssProperties) {
      if (properties[key] == 'inherit') {
        properties.remove(key);
        if (parent[key] case final value?) {
          properties[key] = value;
        }
      }
    }
    return properties;
  }

  void _visit(
    dom.Node node,
    Map<String, String> inherited,
    _TextContext context,
  ) {
    if (node is dom.Text) {
      if (_part == null && node.data.trim().isEmpty) return;
      _ensure(context);
      _append(_part!.runs, node.data, inherited);
      return;
    }
    if (node is! dom.Element || _ignored.contains(node.localName)) return;
    _record(node);
    final properties = _properties(node, inherited);
    final tag = node.localName;
    if (isMathMlRoot(node)) {
      final formula = parseMathMlFormula(node);
      if (formula.displayStyle) {
        _flush();
        _blocks.add(FlowBlock.formula(formula));
      } else {
        _ensure(context);
        _part!.runs.add(FlowInline(text: '', formula: formula));
      }
      return;
    }
    if (tag == 'br') {
      _ensure(context);
      _append(_part!.runs, '\n', properties, preserve: true);
      return;
    }
    if (tag == 'img' || tag == 'svg' || tag == 'hr') {
      if (context.marker?.used == false) _ensure(context);
      _flush();
      _blocks.add(tag == 'hr' ? const FlowBlock.divider() : _image(node));
      return;
    }
    if (tag == 'table') {
      if (context.marker?.used == false) _ensure(context);
      _flush();
      _table(node, properties);
      return;
    }
    if (tag == 'ul' || tag == 'ol') {
      _flush();
      final reversed = node.attributes.containsKey('reversed');
      final count = node.children
          .where((child) => child.localName == 'li')
          .length;
      _lists.add(
        _ListContext(
          tag == 'ol',
          int.tryParse(node.attributes['start'] ?? '') ??
              (reversed ? count : 1),
          reversed ? -1 : 1,
        ),
      );
      for (final child in node.nodes) {
        _visit(child, properties, context);
      }
      _flush();
      _lists.removeLast();
      return;
    }
    if (_blockTags.contains(tag)) {
      _flush();
      var marker = context.marker;
      if (tag == 'li') {
        final list = _lists.lastOrNull;
        final value =
            int.tryParse(node.attributes['value'] ?? '') ?? list?.next ?? 1;
        marker = _Marker(list?.ordered == true ? '$value.' : '•');
        if (list != null) list.next = value + list.step;
      }
      final heading = const {'h1', 'h2', 'h3', 'h4', 'h5', 'h6'}.contains(tag);
      final childContext = _TextContext(
        kind: heading
            ? FlowBlockKind.heading
            : switch (tag) {
                'blockquote' => FlowBlockKind.quote,
                'pre' => FlowBlockKind.preformatted,
                'li' => FlowBlockKind.listItem,
                _ =>
                  context.kind == FlowBlockKind.quote ||
                          context.kind == FlowBlockKind.listItem
                      ? context.kind
                      : FlowBlockKind.paragraph,
              },
        properties: properties,
        headingLevel: heading ? int.parse(tag!.substring(1)) : 1,
        depth: tag == 'li'
            ? (_lists.isEmpty ? 0 : _lists.length - 1)
            : context.depth,
        marker: marker,
      );
      for (final child in node.nodes) {
        _visit(child, properties, childContext);
      }
      if (tag == 'li' && childContext.marker?.used == false) {
        _ensure(childContext);
      }
      _flush();
      return;
    }
    for (final child in node.nodes) {
      _visit(child, properties, context);
    }
  }

  void _ensure(_TextContext context) {
    if (identical(_part?.context, context)) return;
    _flush();
    final marker = context.marker?.used == false ? context.marker!.text : null;
    context.marker?.used = true;
    _part = _TextPart(context, marker);
    if (marker != null) _offset += FlowTextIndex.normalize(marker).length;
  }

  FlowBlock _image(dom.Element node) {
    final alternativeText =
        node.attributes['alt'] ?? node.querySelector('title')?.text ?? '';
    if (!includeImages) {
      return FlowBlock.image(null, alternativeText: alternativeText);
    }
    if (node.localName == 'svg') {
      final wrapped =
          node.children.length == 1 && node.children.single.localName == 'image'
          ? node.children.single
          : null;
      if (wrapped != null &&
          !node.attributes.keys.any(
            (key) => const {'viewBox', 'width', 'height'}.contains(key),
          )) {
        final reference = wrapped.attributes.entries
            .where(
              (entry) =>
                  entry.key.toString() == 'xlink:href' || entry.key == 'href',
            )
            .firstOrNull
            ?.value;
        if (reference != null && _localReference(reference)) {
          return FlowBlock.image(
            resolveImage?.call(reference),
            alternativeText: alternativeText,
          );
        }
      }
      return _svgImage(
        Uint8List.fromList(utf8.encode(node.outerHtml)),
        alternativeText,
      );
    }
    final source = node.attributes['src'];
    final bytes = source == null
        ? null
        : _localReference(source)
        ? resolveImage?.call(source)
        : _inlineImage(source);
    if (bytes != null &&
        (looksLikeSvg(bytes) ||
            Uri.tryParse(source!)?.path.toLowerCase().endsWith('.svg') ==
                true ||
            source.startsWith('data:image/svg+xml'))) {
      return _svgImage(bytes, alternativeText);
    }
    return FlowBlock.image(bytes, alternativeText: alternativeText);
  }

  FlowBlock _svgImage(Uint8List bytes, String alternativeText) {
    try {
      final image = LocalSvgImage(bytes).prepare(resolveRaster: resolveImage);
      return FlowBlock.image(
        image.bytes,
        alternativeText: alternativeText,
        imageMediaType: 'image/svg+xml',
        imageWidth: image.width,
        imageHeight: image.height,
      );
    } on FormatException {
      return FlowBlock.image(null, alternativeText: alternativeText);
    }
  }

  void _append(
    List<FlowInline> runs,
    String value,
    Map<String, String> properties, {
    bool preserve = false,
  }) {
    final whitespace = properties['white-space'];
    var text = preserve || whitespace == 'pre' || whitespace == 'pre-wrap'
        ? value
        : value.replaceAll(_htmlWhitespace, ' ');
    if (!preserve &&
        whitespace != 'pre' &&
        whitespace != 'pre-wrap' &&
        (runs.isEmpty ||
            runs.last.text.endsWith(' ') ||
            runs.last.text.endsWith('\n'))) {
      text = text.replaceFirst(RegExp(r'^ +'), '');
    }
    if (text.isEmpty) return;
    final reference = properties['_href'];
    final target =
        reference != null && _localReference(reference, applicationLinks: true)
        ? resolveLink?.call(reference)
        : null;
    final family = properties['font-family'];
    final weight = properties['font-weight'];
    runs.add(
      FlowInline(
        text: text,
        strong:
            weight == 'bold' ||
            weight == 'bolder' ||
            (int.tryParse(weight ?? '') ?? 0) >= 600,
        emphasized: const {
          'italic',
          'oblique',
        }.contains(properties['font-style']),
        underlined:
            properties['text-decoration']?.contains('underline') == true,
        struckThrough:
            properties['text-decoration']?.contains('line-through') == true,
        monospace: family == 'monospace',
        fontFamily: family == null ? null : _firstFamily(family),
        script: switch (properties['_script']) {
          'sup' => FlowInlineScript.superscript,
          'sub' => FlowInlineScript.subscript,
          _ => FlowInlineScript.normal,
        },
        linkTarget: target == null
            ? null
            : FlowLinkTarget(
                chapterIndex: target.chapterIndex,
                anchor: target.anchor,
                isFootnote: target.isFootnote || properties['_note'] == '1',
              ),
      ),
    );
    _offset += FlowTextIndex.normalize(text).length;
  }

  void _flush() {
    final part = _part;
    _part = null;
    if (part == null || (part.runs.isEmpty && part.marker == null)) return;
    _blocks.add(
      FlowBlock.text(
        List.unmodifiable(part.runs),
        kind: part.context.kind,
        headingLevel: part.context.headingLevel,
        depth: part.context.depth,
        marker: part.marker,
        alignment: switch (part.context.properties['text-align']) {
          'left' || 'start' => FlowBlockAlignment.start,
          'right' || 'end' => FlowBlockAlignment.end,
          'center' => FlowBlockAlignment.center,
          'justify' => FlowBlockAlignment.justify,
          _ => null,
        },
        rightToLeft: switch (part.context.properties['direction']) {
          'rtl' => true,
          'ltr' => false,
          _ => null,
        },
      ),
    );
  }

  void _table(dom.Element table, Map<String, String> properties) {
    final rows = <List<String>>[];
    final cellInlines = <List<List<FlowInline>>>[];
    final images = <FlowBlock>[];
    for (final caption in table.children.where(
      (element) => element.localName == 'caption',
    )) {
      final runs = <FlowInline>[];
      _cell(caption, properties, runs, images);
      if (runs.isNotEmpty) _blocks.add(FlowBlock.text(List.unmodifiable(runs)));
    }
    void visit(dom.Element element, Map<String, String> inherited) {
      if (element.localName == 'caption' ||
          _ignored.contains(element.localName)) {
        return;
      }
      _record(element);
      final own = _properties(element, inherited);
      if (element.localName == 'tr') {
        final cells = <String>[];
        final contents = <List<FlowInline>>[];
        for (final cell in element.children.where(
          (child) => child.localName == 'td' || child.localName == 'th',
        )) {
          final runs = <FlowInline>[];
          _cell(cell, own, runs, images);
          cells.add(runs.map((run) => run.plainText).join());
          contents.add(List.unmodifiable(runs));
        }
        if (cells.isNotEmpty) {
          rows.add(List.unmodifiable(cells));
          cellInlines.add(List.unmodifiable(contents));
        }
        return;
      }
      for (final child in element.children) {
        visit(child, own);
      }
    }

    for (final child in table.children) {
      visit(child, properties);
    }
    if (rows.isNotEmpty) {
      _blocks.add(
        FlowBlock.table(
          FlowTable(
            rows: List.unmodifiable(rows),
            cellInlines: List.unmodifiable(cellInlines),
          ),
        ),
      );
    }
    _blocks.addAll(images);
  }

  void _cell(
    dom.Node node,
    Map<String, String> inherited,
    List<FlowInline> runs,
    List<FlowBlock> images,
  ) {
    if (node is dom.Text) {
      _append(runs, node.data, inherited);
    } else if (node is dom.Element && !_ignored.contains(node.localName)) {
      _record(node);
      final properties = _properties(node, inherited);
      if (isMathMlRoot(node)) {
        runs.add(FlowInline(text: '', formula: parseMathMlFormula(node)));
      } else if (node.localName == 'img') {
        images.add(_image(node));
      } else if (node.localName == 'br') {
        _append(runs, '\n', properties, preserve: true);
      } else {
        for (final child in node.nodes) {
          _cell(child, properties, runs, images);
        }
      }
    }
  }
}

Uint8List? _inlineImage(String source) {
  try {
    final uri = Uri.tryParse(source);
    if (uri?.scheme != 'data') return null;
    final data = uri!.data!;
    if (!const {
      'image/png',
      'image/jpeg',
      'image/gif',
      'image/webp',
      'image/bmp',
      'image/svg+xml',
    }.contains(data.mimeType.toLowerCase())) {
      return null;
    }
    return data.contentAsBytes();
  } on FormatException {
    return null;
  }
}

bool _localReference(String value, {bool applicationLinks = false}) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      (!uri.hasScheme && !uri.hasAuthority ||
          applicationLinks && uri.scheme == 'fbooks');
}

String _firstFamily(String source) {
  final match = RegExp(r'''^\s*(?:"([^"]*)"|'([^']*)'|([^,]*))''')
      .firstMatch(source);
  return (match?.group(1) ?? match?.group(2) ?? match?.group(3) ?? '').trim();
}

class _CssValue {
  const _CssValue(this.value, this.important, this.weight, this.order);
  final String value;
  final bool important;
  final List<int> weight;
  final int order;
  bool overrides(_CssValue previous) {
    if (important != previous.important) return important;
    for (var i = 0; i < weight.length; i++) {
      if (weight[i] != previous.weight[i]) {
        return weight[i] > previous.weight[i];
      }
    }
    return order >= previous.order;
  }
}

Map<dom.Element, Map<String, _CssValue>> _collectStyles(dom.Document document) {
  final result = <dom.Element, Map<String, _CssValue>>{};
  var order = 0;
  void apply(dom.Element element, css.RuleSet rule, List<int> weight) {
    final values = result.putIfAbsent(element, () => {});
    for (final declaration
        in rule.declarationGroup.declarations.whereType<css.Declaration>()) {
      final property = switch (declaration.property.toLowerCase()) {
        'writing-mode' ||
        '-epub-writing-mode' ||
        '-webkit-writing-mode' ||
        '-ms-writing-mode' => 'writing-mode',
        _ => declaration.property,
      };
      if (!_cssProperties.contains(property)) continue;
      final expression = declaration.expression;
      if (expression == null) continue;
      final printer = css.CssPrinter();
      expression.visit(printer);
      final value = _CssValue(
        printer.toString().trim(),
        declaration.important,
        weight,
        order++,
      );
      final previous = values[property];
      if (previous == null || value.overrides(previous)) {
        values[property] = value;
      }
    }
  }

  for (final style in document.querySelectorAll('style')) {
    if (!const {
      '',
      'all',
      'screen',
    }.contains((style.attributes['media'] ?? '').trim().toLowerCase())) {
      continue;
    }
    for (final rule
        in css.parse(style.text).topLevels.whereType<css.RuleSet>()) {
      for (final selector
          in rule.selectorGroup?.selectors ?? <css.Selector>[]) {
        final text = selector.span?.text;
        if (text == null || text.contains(RegExp(r'[:\\]'))) continue;
        final attributes = RegExp(r'\[[^\]]*\]');
        final plain = text.replaceAll(attributes, '');
        final weight = [
          0,
          RegExp(r'#[^\s.#>+~\[]+').allMatches(plain).length,
          RegExp(r'\.[^\s.#>+~\[]+').allMatches(plain).length +
              attributes.allMatches(text).length,
          RegExp(r'(^|[\s>+~])([^\s.#>+~\[]+)')
              .allMatches(plain)
              .where((match) => match.group(2) != '*')
              .length,
        ];
        try {
          for (final element in document.querySelectorAll(text)) {
            apply(element, rule, weight);
          }
        } on FormatException {
          // 超出受控选择器范围的声明由其余可用样式和语义继承补足。
        }
      }
    }
  }
  for (final element in document.querySelectorAll('[style]')) {
    for (final rule
        in css
            .parse('x{${element.attributes['style']}}')
            .topLevels
            .whereType<css.RuleSet>()) {
      apply(element, rule, const [1, 0, 0, 0]);
    }
  }
  return result;
}

/// 使用受控 CSS 级联识别实际正文的竖排声明，包含已展开的包内样式。
Set<FlowLayoutFeature> flowHtmlLayoutFeatures(dom.Document document) =>
    _layoutFeatures(document, _collectStyles(document));

Set<FlowLayoutFeature> _layoutFeatures(
  dom.Document document,
  Map<dom.Element, Map<String, _CssValue>> styles,
) {
  const verticalModes = {
    'vertical-rl',
    'vertical-lr',
    'sideways-rl',
    'sideways-lr',
    'tb-rl',
    'tb-lr',
    'tb',
  };
  bool vertical(dom.Node node, String inherited) {
    if (node is dom.Text) {
      return node.text.trim().isNotEmpty && verticalModes.contains(inherited);
    }
    if (node is! dom.Element || _ignored.contains(node.localName)) return false;
    final declaration = styles[node]?['writing-mode']?.value.toLowerCase();
    final mode = switch (declaration) {
      null || 'inherit' || 'unset' => inherited,
      'initial' || 'revert' || 'revert-layer' => 'horizontal-tb',
      _ => declaration,
    };
    if ({'img', 'svg', 'math', flowFormulaTag}.contains(node.localName)) {
      return verticalModes.contains(mode);
    }
    return node.nodes.any((child) => vertical(child, mode));
  }

  final root = document.documentElement;
  return Set.unmodifiable({
    if (root != null && vertical(root, 'horizontal-tb'))
      FlowLayoutFeature.verticalWriting,
  });
}
