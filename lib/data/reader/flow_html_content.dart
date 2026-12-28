import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_color.dart'
    show splitFlowCssComponents;
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_media.dart';
import 'package:fbooks/application/reader/flow_css_table_spacing.dart';
import 'package:fbooks/application/reader/flow_css_table_dimensions.dart';
import 'package:fbooks/application/reader/flow_css_empty_cells.dart';
import 'package:fbooks/application/reader/flow_css_table_border_model.dart';
import 'package:fbooks/application/reader/flow_css_background.dart';
import 'package:fbooks/application/reader/flow_css_padding.dart';
import 'package:fbooks/application/reader/flow_css_margin.dart';
import 'package:fbooks/application/reader/flow_css_list_defaults.dart';
import 'package:fbooks/application/reader/flow_css_font_weight.dart';
import 'package:fbooks/application/reader/flow_css_font_style.dart';
import 'package:fbooks/application/reader/flow_css_font_family.dart';
import 'package:fbooks/application/reader/flow_css_font_family_value.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';
import 'package:fbooks/application/reader/flow_css_text_decoration.dart';
import 'package:fbooks/domain/reading/flow_text_decoration_line.dart';
import 'package:fbooks/application/reader/flow_css_decoration.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/reader/flow_list_marker.dart';
import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/application/reader/flow_counter_symbols.dart';
import 'package:fbooks/application/reader/flow_css_presentation_value.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_box_margin.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/application/reader/flow_formula_codec.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/data/reader/local_svg_image.dart';
import 'package:fbooks/data/reader/mathml_formula.dart';
import 'package:fbooks/data/reader/flow_html_table_span.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

part 'flow_spatial_layout.dart';

/// 清洗后的语义正文及其规范坐标中的锚点。重复锚点保留全部候选。
class FlowHtmlContent {
  const FlowHtmlContent({
    required this.blocks,
    required this.anchors,
    this.layoutFeatures = const {},
    this.requiresSpatialLayout = false,
  });
  final List<FlowBlock> blocks;
  final Set<FlowLayoutFeature> layoutFeatures;
  final bool requiresSpatialLayout;
  final Map<String, List<int>> anchors;
  String get text => flowBlocksText(blocks);
}

/// 与原版按相同顺序编号。标题、隐藏元素和公式在后续排版中可能被移除。
List<dom.Element> indexFlowMedia(dom.Document document) {
  final nodes = <dom.Element>[];
  media: for (final node in document.querySelectorAll('audio, video')) {
    node.attributes.remove('data-fbooks-media');
    for (var parent = node.parent; parent != null; parent = parent.parent) {
      if (const {'script', 'iframe', 'object', 'embed'}.contains(parent.localName)) {
        continue media;
      }
    }
    node.attributes['data-fbooks-media'] = '${nodes.length}';
    nodes.add(node);
  }
  return nodes;
}

/// 在原版登记链接和图片之前折叠媒体回退内容，避免为不会显示的子节点授权。
/// 保留直接的 source 供 EPUB 选择播放资源，正文计数与标准阅读一致。
void flattenOriginalMediaFallback(dom.Element player) {
  final sources = player.children
      .where((child) => child.localName == 'source')
      .toList();
  for (final node in player.querySelectorAll('style,script,template,svg,title')) {
    node.remove();
  }
  final fallback = player.text;
  player.text = fallback;
  for (final source in sources) {
    player.append(source);
  }
}

/// 将 HTML 转换为受控语义块及规范正文锚点。
///
/// [listMarkerMode] 默认保留标记正文；使用装饰模式前须核对格式已有的持久化坐标。
/// [preserveBlockStyles] 显式保留受控块样式，不改变既有格式的默认呈现。
FlowHtmlContent parseFlowHtml(
  String source, {
  FlowLinkTarget? Function(String reference)? resolveLink,
  Uint8List? Function(String reference)? resolveImage,
  int? mediaChapter,
  bool includeImages = true,
  bool inlineImages = false,
  bool preserveBlockStyles = false,
  FlowListMarkerMode listMarkerMode = FlowListMarkerMode.text,
}) {
  final document = html.parse(source);
  return withFlowCssMatchCache(
    document,
    () => _FlowHtmlParser(
      document,
      resolveLink,
      resolveImage,
      mediaChapter,
      includeImages,
      inlineImages,
      listMarkerMode,
      preserveBlockStyles,
    ).parse(),
  );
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
  'vertical-align',
  'direction',
  'white-space',
  'writing-mode',
};
String? _listTypeHint(dom.Element element) {
  if (!const {'ol', 'ul', 'li'}.contains(element.localName)) return null;
  final type = element.attributes['type'];
  final bullet = type?.toLowerCase();
  if (element.localName != 'ol' &&
      const {'disc', 'circle', 'square'}.contains(bullet)) {
    return bullet;
  }
  if (element.localName == 'ul') return null;
  return switch (type) {
    '1' => 'decimal',
    'a' => 'lower-alpha',
    'A' => 'upper-alpha',
    'i' => 'lower-roman',
    'I' => 'upper-roman',
    _ => null,
  };
}

final _htmlWhitespace = RegExp(r'[\t\r\n\f ]+');

FlowBlockKind? _semanticBoxKind(String? tag) => switch (tag) {
  'p' => FlowBlockKind.paragraph,
  'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6' => FlowBlockKind.heading,
  'blockquote' => FlowBlockKind.quote,
  'pre' => FlowBlockKind.preformatted,
  'li' => FlowBlockKind.listItem,
  'table' => FlowBlockKind.table,
  _ => null,
};

class _TextContext {
  _TextContext({
    required this.kind,
    required this.properties,
    this.headingLevel = 1,
    this.boxKind,
    this.depth = 0,
    this.marker,
  });
  final FlowBlockKind kind;
  final FlowBlockKind? boxKind;
  final Map<String, String> properties;
  final int headingLevel;
  final int depth;
  final _Marker? marker;
}

class _Marker {
  _Marker(this.text, this.image, {this.separator = ' ', this.parts});
  final String text;
  final String separator;
  final FlowListMarkerImage? image;
  final List<FlowListMarkerPart>? parts;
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
    this.mediaChapter,
    this.includeImages,
    this.inlineImages,
    this.listMarkerMode,
    this.preserveBlockStyles,
  );
  final int? mediaChapter;

  FlowInline? _media(dom.Element node) {
    final chapter = mediaChapter;
    if (chapter == null ||
        (node.localName != 'audio' && node.localName != 'video')) {
      return null;
    }
    final index = int.tryParse(node.attributes['data-fbooks-media'] ?? '');
    if (index == null) return null;
    return FlowInline(
      text: '',
      media: (
        chapter: chapter,
        index: index,
        video: node.localName == 'video',
        label: (node.attributes['title'] ?? node.attributes['aria-label'] ?? '')
            .trim(),
      ),
    );
  }

  final bool includeImages;
  final bool inlineImages;
  late final _mixedImages = _flowMixedImages(document);
  final bool preserveBlockStyles;
  final FlowListMarkerMode listMarkerMode;
  final dom.Document document;
  final FlowLinkTarget? Function(String)? resolveLink;
  final Uint8List? Function(String)? resolveImage;
  final _blocks = <FlowBlock>[];
  final _anchors = <String, List<int>>{};
  final _lists = <_ListContext>[];
  final _recorded = <dom.Element>{};
  final _markerImages = <String, Uint8List?>{};
  late final _counters = FlowCounterRegistry(
    document
        .querySelectorAll('style')
        .where((style) => flowCssMediaApplies(style.attributes['media'] ?? ''))
        .map((style) => style.text),
  );
  late final _styles = resolveFlowCss(
    document,
    presentationalHints: (element) => {
      'text-align': ?element.attributes['align'],
      'vertical-align': ?element.attributes['valign'],
    },
    userAgentDeclarations: preserveBlockStyles
        ? (element) => switch (element.localName) {
            'caption' => const {'text-align': 'center'},
            // 中置默认属于行组，单元格继承才能保留作者在行／行组上的对齐。
            'thead' || 'tbody' || 'tfoot' => const {'vertical-align': 'middle'},
            'tr' => {
              'vertical-align': element.parent?.localName == 'table'
                  ? 'middle'
                  : 'inherit',
            },
            'td' || 'th' => const {'vertical-align': 'inherit'},
            _ => const {},
          }
        : null,
    properties: {
      ..._cssProperties,
      if (inlineImages) ...{
        'width',
        'height',
        'float',
        'clear',
        ..._spatialProperties,
      },
      if (listMarkerMode == FlowListMarkerMode.decoration)
        ...flowCssListStyleProperties,
    },
    expandDeclaration: (property, value) =>
        expandFlowCssPresentationDeclarations(
          property,
          value,
          counterName: listMarkerMode == FlowListMarkerMode.decoration
              ? parseFlowCounterStyleName
              : null,
        ),
  );

  late final _backgrounds = preserveBlockStyles && includeImages
      ? resolveFlowCssBackgrounds(document, resolveImage: resolveImage)
      : const <dom.Element, FlowCssBackground>{};

  late final _tableSpacings = preserveBlockStyles
      ? resolveFlowCssTableSpacing(document)
      : const <dom.Element, FlowTableSpacing>{};
  late final _emptyCells = preserveBlockStyles
      ? resolveFlowCssEmptyCells(document)
      : const <dom.Element, bool>{};
  late final _tableBorderModels = preserveBlockStyles
      ? resolveFlowCssTableBorderModels(document)
      : const <dom.Element, bool>{};

  bool get _preserveListLayout =>
      preserveBlockStyles && listMarkerMode == FlowListMarkerMode.decoration;

  late final _paddings = preserveBlockStyles
      ? resolveFlowCssPadding(
          document,
          userAgentDeclarations: _preserveListLayout
              ? flowCssListBoxDefaults
              : null,
        )
      : const <dom.Element, FlowDirectionalBoxInsets>{};

  late final _floatMargins = preserveBlockStyles
      ? _margins
      : resolveFlowCssMargin(document);

  late final _margins = preserveBlockStyles
      ? resolveFlowCssMargin(
          document,
          userAgentDeclarations: _preserveListLayout
              ? flowCssListBoxDefaults
              : null,
        )
      : const <dom.Element, FlowDirectionalBoxMargin>{};

  late final _fontStyles = preserveBlockStyles
      ? resolveFlowCssFontStyles(document)
      : const <dom.Element, FlowFontStyle>{};

  late final _fontFamilies = preserveBlockStyles
      ? resolveFlowCssFontFamilies(document)
      : const <dom.Element, List<String>>{};

  late final _textDecorationLines = preserveBlockStyles
      ? resolveFlowCssTextDecorationLines(document)
      : const <dom.Element, Set<FlowTextDecorationLine>>{};

  late final _fontWeights = preserveBlockStyles
      ? resolveFlowCssFontWeights(document)
      : const <dom.Element, int>{};

  late final _decorations = preserveBlockStyles
      ? resolveFlowCssDecoration(document)
      : const <dom.Element, FlowDirectionalBoxDecoration>{};

  late final _tableHeights = preserveBlockStyles
      ? resolveFlowCssTableHeights(document)
      : const <dom.Element, FlowLength>{};

  late final _tableWidths = preserveBlockStyles
      ? resolveFlowCssTableWidths(document)
      : const <dom.Element, FlowLength>{};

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
      requiresSpatialLayout:
          inlineImages &&
          includeImages &&
          _requiresSpatialLayout(
            document,
            _styles,
            () => preserveBlockStyles
                ? _backgrounds
                : resolveFlowCssBackgrounds(
                    document,
                    resolveImage: resolveImage,
                  ),
          ),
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
      // 表头仅在父级计算对齐为初始值时默认居中，自身作者声明仍覆盖此默认。
      if (preserveBlockStyles &&
          tag == 'th' &&
          (parent['text-align'] == null || parent['text-align'] == 'start'))
        'text-align': 'center',
      if (_preserveListLayout && !parent.containsKey('list-style-position'))
        'list-style-position': 'outside',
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
      if (listMarkerMode == FlowListMarkerMode.decoration)
        'list-style-type':
            _listTypeHint(element) ??
            (tag == 'ol'
                ? 'decimal'
                : tag == 'ul'
                ? (_preserveListLayout
                      ? flowCssDefaultUnorderedListType(element)
                      : 'disc')
                : parent['list-style-type'] ?? 'disc'),
      'direction': ?element.attributes['dir']?.toLowerCase(),
      ...?_styles[element],
      if (preserveBlockStyles) 'font-weight': _fontWeights[element]!.toString(),
      if (preserveBlockStyles) 'font-style': _fontStyles[element]!.name,
      if (preserveBlockStyles)
        'font-family': _fontFamilies[element]!.isEmpty
            ? 'initial'
            : _fontFamilies[element]!.map(serializeFlowCssString).join(','),
      if (preserveBlockStyles)
        'text-decoration': _textDecorationLines[element]!.isEmpty
            ? 'none'
            : _textDecorationLines[element]!
                  .map(
                    (line) => switch (line) {
                      FlowTextDecorationLine.underline => 'underline',
                      FlowTextDecorationLine.overline => 'overline',
                      FlowTextDecorationLine.lineThrough => 'line-through',
                    },
                  )
                  .join(' '),
      if (tag == 'a' && element.attributes['href'] != null)
        '_href': element.attributes['href']!,
      if (tag == 'a' &&
          (element.attributes['epub:type'] == 'noteref' ||
              element.attributes['role'] == 'doc-noteref' ||
              element.attributes['rel'] == 'footnote'))
        '_note': '1',
    };
    for (final key in {..._cssProperties, ...flowCssListStyleProperties}) {
      if (properties[key] == 'inherit' ||
          (flowCssListStyleProperties.contains(key) ||
                  key == 'direction' ||
                  key == 'text-align') &&
              properties[key] == 'unset') {
        properties.remove(key);
        if (parent[key] case final value?) {
          properties[key] = value;
        }
      }
    }
    if (properties['list-style-type'] == 'initial') {
      properties['list-style-type'] = 'disc';
    }
    if (properties['direction'] == 'initial') properties['direction'] = 'ltr';
    if (properties['text-align'] == 'initial') {
      properties['text-align'] = 'start';
    }
    if (const {'initial', 'unset'}.contains(properties['vertical-align'])) {
      properties['vertical-align'] = 'baseline';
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
    final background = _backgrounds[node];
    final padding = _paddings[node];
    final margin = _margins[node];
    final candidate = _decorations[node];
    final decoration = candidate?.hasPaint == true ? candidate : null;
    if ((background != null ||
            padding != null ||
            margin != null ||
            decoration != null) &&
        (_blockTags.contains(node.localName) ||
            const {'ul', 'ol', 'table'}.contains(node.localName))) {
      _flush();
      final start = _blocks.length;
      _visitElement(node, properties, context);
      _flush();
      final children = List<FlowBlock>.unmodifiable(_blocks.sublist(start));
      _blocks.removeRange(start, _blocks.length);
      if (children.isNotEmpty ||
          padding != null ||
          margin != null ||
          decoration != null) {
        _blocks.add(
          FlowBlock.group(
            children,
            background: background?.toFlowBackground(),
            padding: padding,
            margin: margin,
            boxKind: _semanticBoxKind(node.localName),
            isListContainer:
                _preserveListLayout &&
                const {'ol', 'ul'}.contains(node.localName),
            decoration: decoration,
          ),
        );
      }
    } else {
      _visitElement(node, properties, context);
    }
  }

  void _visitElement(
    dom.Element node,
    Map<String, String> properties,
    _TextContext context,
  ) {
    final tag = node.localName;
    if (_media(node) case final media?) {
      _ensure(context);
      _part!.runs.add(media);
      // 继续解析回退正文，保留已有搜索、批注与朗读坐标。
    }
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
      if (inlineImages && _clearSide(node) != null) {
        _clear(node);
        return;
      }
      _append(_part!.runs, '\n', properties, preserve: true);
      return;
    }
    if (inlineImages && tag == 'figure' && _figure(node, properties)) return;
    if (inlineImages && (tag == 'img' || tag == 'svg')) {
      final side = _floatSide(node);
      if (side != null ||
          _mixedImages.contains(node) && _styles[node]?['display'] != 'block') {
        _ensure(context);
        _clear(node);
        _part!.runs.add(_picture(node, properties, side: side));
        return;
      }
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
      final reversed = tag == 'ol' && node.attributes.containsKey('reversed');
      final count = node.children
          .where((child) => child.localName == 'li')
          .length;
      _lists.add(
        _ListContext(
          tag == 'ol',
          (tag == 'ol' ? int.tryParse(node.attributes['start'] ?? '') : null) ??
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
            (list?.ordered == true
                ? int.tryParse(node.attributes['value'] ?? '')
                : null) ??
            list?.next ??
            1;
        final type =
            properties['list-style-type'] ??
            (list?.ordered == true ? 'decimal' : 'disc');
        final custom =
            listMarkerMode == FlowListMarkerMode.decoration &&
            _counters.contains(type);
        final image = _markerImage(properties);
        marker = _Marker(
          listMarkerMode == FlowListMarkerMode.decoration
              ? custom
                    ? _counters.marker(value, type)
                    : formatFlowListMarker(value, type)
              : list?.ordered == true
              ? '$value.'
              : '•',
          image,
          separator: custom ? '' : ' ',
          parts: custom && image == null ? _markerParts(value, type) : null,
        );
        if (list != null) list.next = value + list.step;
      }
      final heading = const {'h1', 'h2', 'h3', 'h4', 'h5', 'h6'}.contains(tag);
      final childContext = _TextContext(
        boxKind: _semanticBoxKind(tag),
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
      if (inlineImages && _clearSide(node) != null) {
        _ensure(childContext);
        _clear(node);
      }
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

  FlowListMarkerImage? _markerImage(Map<String, String> properties) {
    if (listMarkerMode != FlowListMarkerMode.decoration || !includeImages) {
      return null;
    }
    final image = (properties['list-style-image'] ?? '').trim();
    final reference = parseFlowCssListImageReference(image);
    if (reference == null) return null;
    final bytes = _markerBytes(reference);
    if (bytes == null) return null;
    return FlowListMarkerImage(
      bytes: bytes,
      inside: properties['list-style-position'] == 'inside',
    );
  }

  List<FlowListMarkerPart>? _markerParts(int value, String type) {
    if (!includeImages) return null;
    final content = _counters.symbolMarker(value, type);
    if (content.plainText != null) return null;
    final parts = <FlowListMarkerPart>[];
    for (final symbol in content.symbols) {
      switch (symbol) {
        case FlowCounterTextSymbol():
          parts.add(FlowListMarkerText(symbol.text));
        case FlowCounterImageSymbol():
          final bytes = _markerBytes(symbol.reference);
          if (bytes == null) return null;
          parts.add(FlowListMarkerRaster(bytes));
      }
    }
    return List.unmodifiable(parts);
  }

  Uint8List? _markerBytes(String reference) =>
      _markerImages.putIfAbsent(reference, () {
        final inline = decodeFlowCssRaster(reference);
        if (inline != null) return inline;
        if (!_localReference(reference) ||
            !RegExp(
              r'\.(png|jpe?g|gif|webp|bmp)$',
              caseSensitive: false,
            ).hasMatch(Uri.parse(reference).path)) {
          return null;
        }
        final resolved = resolveImage?.call(reference);
        return resolved == null || resolved.isEmpty || looksLikeSvg(resolved)
            ? null
            : resolved;
      });

  void _ensure(_TextContext context) {
    if (identical(_part?.context, context)) return;
    _flush();
    final marker = context.marker?.used == false ? context.marker!.text : null;
    context.marker?.used = true;
    _part = _TextPart(context, marker);
    if (marker != null && listMarkerMode == FlowListMarkerMode.text) {
      _offset += FlowTextIndex.normalize(marker).length;
    }
  }

  FlowFloatSide? _floatSide(dom.Element node) =>
      switch (_styles[node]?['float']?.trim().toLowerCase()) {
        'left' => FlowFloatSide.left,
        'right' => FlowFloatSide.right,
        _ => null,
      };

  FlowClear? _clearSide(dom.Element node) =>
      switch (_styles[node]?['clear']?.trim().toLowerCase()) {
        'left' => FlowClear.left,
        'right' => FlowClear.right,
        'both' => FlowClear.both,
        _ => null,
      };

  void _clear(dom.Element node) {
    if (_clearSide(node) case final side?) {
      _part!.runs.add(FlowInline(text: '', clear: side));
    }
  }

  FlowInline _picture(
    dom.Element node,
    Map<String, String> properties, {
    FlowFloatSide? side,
    dom.Element? figure,
  }) {
    final image = _image(node);
    final style = _styles[node];
    FlowLength? dimension(String key) {
      final value =
          (figure == null ? null : _styles[figure]?[key]) ??
          style?[key] ??
          node.attributes[key]?.trim();
      if (value == null) return null;
      final pixels = double.tryParse(value);
      if (pixels != null && pixels.isFinite && pixels >= 0) {
        return FlowLength(pixels);
      }
      return parseFlowCssLength(value);
    }

    return FlowInline(
      text: '',
      imageBytes: image.imageBytes,
      imageMimeType: image.imageMediaType,
      linkTarget: _link(properties),
      floating: side == null
          ? null
          : (
              side: side,
              margin: _floatMargins[figure ?? node],
              figure: figure != null,
            ),
      imageLayout: (
        width: dimension('width'),
        height: dimension('height'),
        alignment: style?['vertical-align'] ?? 'baseline',
        alt: image.alternativeText,
        intrinsicWidth: image.imageWidth,
        intrinsicHeight: image.imageHeight,
      ),
    );
  }

  // 单图与其后图注组成一个分页单元。复杂结构继续逐节点读取，避免吞掉正文。
  bool _figure(dom.Element node, Map<String, String> properties) {
    final children = node.children;
    if (children.isEmpty ||
        children.length > 2 ||
        node.nodes.whereType<dom.Text>().any((n) => n.data.trim().isNotEmpty)) {
      return false;
    }
    final wrapper = children.first;
    final linked =
        wrapper.localName == 'a' &&
        wrapper.children.length == 1 &&
        wrapper.text.trim().isEmpty;
    final picture = linked ? wrapper.children.single : wrapper;
    if (!const {'img', 'svg'}.contains(picture.localName)) return false;
    final caption = children.length == 2 ? children.last : null;
    if (caption != null &&
        (caption.localName != 'figcaption' ||
            caption.querySelector('img,svg,video,audio,table,math,figure') !=
                null)) {
      return false;
    }
    final side = _floatSide(node) ?? _floatSide(picture);
    if (side == null && caption == null) return false;
    _flush();
    if (linked) _record(wrapper);
    _record(picture);
    final inherited = linked ? _properties(wrapper, properties) : properties;
    final runs = <FlowInline>[
      if (_clearSide(node) case final clear?)
        FlowInline(text: '', clear: clear),
      _picture(
        picture,
        _properties(picture, inherited),
        side: side ?? FlowFloatSide.center,
        figure: node,
      ),
    ];
    if (caption != null) _cell(caption, properties, runs, []);
    _blocks.add(FlowBlock.text(List.unmodifiable(runs)));
    return true;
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

  List<String>? _computedFontFamilies(Map<String, String> properties) =>
      preserveBlockStyles
      ? parseFlowCssFontFamilies(properties['font-family'] ?? '') ?? const []
      : null;

  FlowLinkTarget? _link(Map<String, String> properties) {
    final reference = properties['_href'];
    final target =
        reference != null && _localReference(reference, applicationLinks: true)
        ? resolveLink?.call(reference)
        : null;
    return target == null
        ? null
        : FlowLinkTarget(
            chapterIndex: target.chapterIndex,
            anchor: target.anchor,
            isFootnote: target.isFootnote || properties['_note'] == '1',
          );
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
    final family = properties['font-family'];
    final families = _computedFontFamilies(properties);
    final weight = properties['font-weight'];
    final decoration = properties['text-decoration'] ?? '';
    runs.add(
      FlowInline(
        text: text,
        fontFamilies: families,
        fontStyle: preserveBlockStyles
            ? (properties['font-style'] == 'italic'
                  ? FlowFontStyle.italic
                  : FlowFontStyle.normal)
            : null,
        fontWeight: preserveBlockStyles ? int.tryParse(weight ?? '') : null,
        strong:
            weight == 'bold' ||
            weight == 'bolder' ||
            (int.tryParse(weight ?? '') ?? 0) >= 600,
        emphasized: const {
          'italic',
          'oblique',
        }.contains(properties['font-style']),
        underlined: decoration.contains('underline'),
        struckThrough: decoration.contains('line-through'),
        decorationLines: preserveBlockStyles
            ? Set.unmodifiable({
                if (decoration.contains('underline'))
                  FlowTextDecorationLine.underline,
                if (decoration.contains('overline'))
                  FlowTextDecorationLine.overline,
                if (decoration.contains('line-through'))
                  FlowTextDecorationLine.lineThrough,
              })
            : null,
        monospace: families == null
            ? family == 'monospace'
            : families.length == 1 && families.single == 'monospace',
        fontFamily: families == null
            ? (family == null ? null : _firstFamily(family))
            : families.firstOrNull,
        script: switch (properties['_script']) {
          'sup' => FlowInlineScript.superscript,
          'sub' => FlowInlineScript.subscript,
          _ => FlowInlineScript.normal,
        },
        linkTarget: _link(properties),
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
        fontFamilies: _computedFontFamilies(part.context.properties),
        fontStyle: preserveBlockStyles
            ? (part.context.properties['font-style'] == 'italic'
                  ? FlowFontStyle.italic
                  : FlowFontStyle.normal)
            : null,
        fontWeight: preserveBlockStyles
            ? int.tryParse(part.context.properties['font-weight'] ?? '')
            : null,
        boxKind: part.context.boxKind,
        headingLevel: part.context.headingLevel,
        depth: part.context.depth,
        marker: part.marker?.isEmpty == true ? null : part.marker,
        markerMode: listMarkerMode,
        markerOutside: listMarkerMode == FlowListMarkerMode.decoration
            ? switch (part.context.properties['list-style-position']) {
                'inside' => false,
                'outside' || 'initial' => true,
                _ => null,
              }
            : null,
        markerSeparator: part.context.marker?.separator ?? ' ',
        markerImage: part.marker == null ? null : part.context.marker?.image,
        markerParts: part.marker == null ? null : part.context.marker?.parts,
        alignment: _alignment(part.context.properties),
        rightToLeft: switch (part.context.properties['direction']) {
          'rtl' => true,
          'ltr' => false,
          _ => null,
        },
      ),
    );
  }

  FlowBlockAlignment? _alignment(Map<String, String> properties) =>
      switch (properties['text-align']) {
        'left' => FlowBlockAlignment.left,
        'right' => FlowBlockAlignment.right,
        'start' => FlowBlockAlignment.start,
        'end' => FlowBlockAlignment.end,
        'center' => FlowBlockAlignment.center,
        'justify' => FlowBlockAlignment.justify,
        _ => null,
      };

  void _table(dom.Element table, Map<String, String> properties) {
    final blockStart = _blocks.length;
    final rows = <List<String>>[];
    final cellInlines = <List<List<FlowInline>>>[];
    final cellStyles = <List<FlowTableCellStyle>>[];
    final rowLayout = <FlowTableRowLayout>[];
    final rowGroups = <FlowTableTrackLayout>[];
    final columnLayout = <FlowTableTrackLayout>[];
    final columnGroups = <FlowTableTrackLayout>[];
    var declaredColumns = 0;
    if (preserveBlockStyles) {
      void column(dom.Element element) {
        final span = parseFlowHtmlTableSpan(element.attributes['span']);
        columnLayout.add(
          FlowTableTrackLayout(
            start: declaredColumns,
            span: span,
            minimumWidth: _tableWidths[element],
            decoration: _decorations[element],
          ),
        );
        declaredColumns += span;
      }

      for (final element in table.children) {
        if (element.localName == 'col') {
          column(element);
        } else if (element.localName == 'colgroup') {
          final start = declaredColumns;
          final columns = element.children
              .where((child) => child.localName == 'col')
              .toList();
          if (columns.isEmpty) {
            declaredColumns += parseFlowHtmlTableSpan(
              element.attributes['span'],
            );
          } else {
            for (final child in columns) {
              column(child);
            }
          }
          columnGroups.add(
            FlowTableTrackLayout(
              start: start,
              span: declaredColumns - start,
              minimumWidth: _tableWidths[element],
              decoration: _decorations[element],
            ),
          );
        }
      }
    }
    var nextGroup = 0;
    final images = <FlowBlock>[];
    for (final caption in table.children.where(
      (element) => element.localName == 'caption',
    )) {
      final runs = <FlowInline>[];
      _cell(caption, properties, runs, images);
      if (runs.isNotEmpty) {
        final own = _properties(caption, properties);
        _blocks.add(
          FlowBlock.text(
            List.unmodifiable(runs),
            alignment: preserveBlockStyles ? _alignment(own) : null,
            rightToLeft: preserveBlockStyles
                ? switch (own['direction']) {
                    'rtl' => true,
                    'ltr' => false,
                    _ => null,
                  }
                : null,
          ),
        );
      }
    }
    void visit(dom.Element element, Map<String, String> inherited, int group) {
      if (element.localName == 'caption' ||
          _ignored.contains(element.localName)) {
        return;
      }
      _record(element);
      final isRowGroup = const {
        'thead',
        'tbody',
        'tfoot',
      }.contains(element.localName);
      final groupStart = rowLayout.length;
      if (isRowGroup) {
        group = ++nextGroup;
      }
      final own = _properties(element, inherited);
      if (element.localName == 'tr') {
        final cells = <String>[];
        final contents = <List<FlowInline>>[];
        final styles = <FlowTableCellStyle>[];
        final spans = <FlowTableCellSpan>[];
        for (final cell in element.children.where(
          (child) => child.localName == 'td' || child.localName == 'th',
        )) {
          final runs = <FlowInline>[];
          _cell(cell, own, runs, images);
          cells.add(runs.map((run) => run.plainText).join());
          contents.add(List.unmodifiable(runs));
          if (preserveBlockStyles) {
            spans.add(
              FlowTableCellSpan(
                columnSpan: parseFlowHtmlTableSpan(cell.attributes['colspan']),
                rowSpan: parseFlowHtmlTableSpan(
                  cell.attributes['rowspan'],
                  rows: true,
                ),
              ),
            );
            final properties = _properties(cell, own);
            styles.add(
              FlowTableCellStyle(
                minimumHeight: _tableHeights[cell],
                minimumWidth: _tableWidths[cell],
                hideEmptyDecoration:
                    (_emptyCells[cell] ?? false) &&
                    !_hasCellContent(cell, properties),
                verticalAlignment: switch (properties['vertical-align']) {
                  'top' ||
                  'sub' ||
                  'super' => FlowTableCellVerticalAlignment.top,
                  'middle' => FlowTableCellVerticalAlignment.middle,
                  'bottom' => FlowTableCellVerticalAlignment.bottom,
                  _ => FlowTableCellVerticalAlignment.baseline,
                },
                padding: _paddings[cell],
                decoration: _decorations[cell],
                background: _backgrounds[cell]?.toFlowBackground(),
                alignment: _alignment(properties),
                rightToLeft: switch (properties['direction']) {
                  'rtl' => true,
                  'ltr' => false,
                  _ => null,
                },
              ),
            );
          }
        }
        if (preserveBlockStyles) {
          rowLayout.add(
            FlowTableRowLayout(
              decoration: _decorations[element],
              minimumHeight: _tableHeights[element],
              group: group,
              sourceIndex: cells.isEmpty ? null : rows.length,
              cells: List.unmodifiable(spans),
            ),
          );
        }
        if (cells.isNotEmpty) {
          rows.add(List.unmodifiable(cells));
          cellInlines.add(List.unmodifiable(contents));
          if (preserveBlockStyles) cellStyles.add(List.unmodifiable(styles));
        }
        return;
      }
      for (final child in element.children) {
        visit(child, own, group);
      }
      if (preserveBlockStyles && isRowGroup && rowLayout.length > groupStart) {
        rowGroups.add(
          FlowTableTrackLayout(
            start: groupStart,
            span: rowLayout.length - groupStart,
            decoration: _decorations[element],
          ),
        );
      }
    }

    for (final child in table.children) {
      visit(child, properties, 0);
    }
    if (rows.isNotEmpty) {
      _blocks.add(
        FlowBlock.table(
          FlowTable(
            collapsedBorders: _tableBorderModels[table] ?? false,
            background: _backgrounds[table]?.toFlowBackground(),
            decoration: _decorations[table],
            declaredColumns: declaredColumns,
            columnLayout: List.unmodifiable(columnLayout),
            columnGroups: List.unmodifiable(columnGroups),
            rowGroups: List.unmodifiable(rowGroups),
            rowLayout: List.unmodifiable(rowLayout),
            spacing: _tableSpacings[table],
            rightToLeft: switch (properties['direction']) {
              'rtl' => true,
              'ltr' => false,
              _ => null,
            },
            rows: List.unmodifiable(rows),
            cellInlines: List.unmodifiable(cellInlines),
            cellStyles: List.unmodifiable(cellStyles),
          ),
        ),
      );
    }
    if (preserveBlockStyles &&
        rows.isNotEmpty &&
        _blocks.length > blockStart + 1) {
      final children = List<FlowBlock>.unmodifiable(
        _blocks.sublist(blockStart),
      );
      _blocks.removeRange(blockStart, _blocks.length);
      _blocks.add(FlowBlock.group(children, boxKind: FlowBlockKind.table));
    }
    _blocks.addAll(images);
  }

  bool _hasCellContent(dom.Element cell, Map<String, String> properties) {
    final preserve = const {
      'pre',
      'pre-wrap',
    }.contains(properties['white-space']);
    for (final node in cell.nodes) {
      if (node is dom.Element && !_ignored.contains(node.localName)) {
        return true;
      }
      if (node is dom.Text &&
          (preserve
              ? node.data.isNotEmpty
              : node.data.replaceAll(_htmlWhitespace, '').isNotEmpty)) {
        return true;
      }
    }
    return false;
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
      if (_media(node) case final media?) runs.add(media);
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
      'image/x-ms-bmp',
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

/// 同一连续行内容中同时出现正文和图片。跨块、图注和 SVG 内部文字不拼接。
bool flowHasMixedImages(dom.Document document) =>
    _flowMixedImages(document).isNotEmpty;

Set<dom.Element> _flowMixedImages(dom.Document document) {
  final mixed = <dom.Element>{};
  final pending = <dom.Element>[];
  var text = false;
  void finish() {
    if (text) mixed.addAll(pending);
    pending.clear();
    text = false;
  }

  void visit(dom.Node node) {
    if (node is dom.Text) {
      text = text || node.data.trim().isNotEmpty;
      return;
    }
    if (node is! dom.Element || _ignored.contains(node.localName)) return;
    final tag = node.localName;
    if (tag == 'img' || tag == 'svg') {
      pending.add(node);
      return;
    }
    final block =
        _blockTags.contains(tag) ||
        const {
          'figure',
          'figcaption',
          'table',
          'td',
          'th',
          'hr',
          'br',
        }.contains(tag);
    if (block) finish();
    node.nodes.forEach(visit);
    if (block) finish();
  }

  if (document.body case final body?) visit(body);
  finish();
  return mixed;
}

Set<FlowLayoutFeature> flowHtmlLayoutFeatures(dom.Document document) =>
    flowHtmlLayout(document).features;

/// 旧版 EPUB 的正文使用同一份已展开的 CSS 判断竖排和空间布局依赖。
({Set<FlowLayoutFeature> features, bool spatial}) flowHtmlLayout(
  dom.Document document,
) {
  final styles = resolveFlowCss(
    document,
    properties: {..._cssProperties, ..._spatialProperties},
  );
  return (
    features: _layoutFeatures(document, styles),
    spatial: _requiresSpatialLayout(
      document,
      styles,
      () => resolveFlowCssBackgrounds(document),
    ),
  );
}

Set<FlowLayoutFeature> _layoutFeatures(
  dom.Document document,
  Map<dom.Element, Map<String, String>> styles,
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
    final declaration = styles[node]?['writing-mode']?.toLowerCase();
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
