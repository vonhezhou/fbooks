import 'dart:typed_data';

import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/flow_text_decoration_line.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/flow_formula.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/flow_background_image.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_box_margin.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';

/// Extracted, reflowable content shared by every flow-reading format.
class FlowDocument {
  const FlowDocument({
    required this.publicationId,
    required this.chapters,
    this.tableOfContents = const [],
    this.pageDirection = FlowReadingDirection.automatic,
  });

  final PublicationId publicationId;
  final FlowReadingDirection pageDirection;
  final List<FlowChapter> chapters;
  final List<FlowTableOfContentsEntry> tableOfContents;
}

class FlowTableOfContentsEntry {
  const FlowTableOfContentsEntry({
    required this.title,
    required this.chapterIndex,
    this.anchor,
  });

  final String title;
  final int chapterIndex;
  final String? anchor;
}

class FlowChapter {
  const FlowChapter({
    required this.index,
    required this.title,
    required this.text,
    this.inlines = const [],
    this.transitionalHtml,
    this.fixedLayoutHtml,
    this.estimatedCharacterCount,
    this.sourceKey,
    this.embeddedFonts = const [],
    this.blocks = const [],
    this.layoutFeatures = const {},
    this.hasMixedImages = false,
    this.requiresSpatialLayout = false,
  });

  final int index;
  final String title;
  final String text;
  final String? sourceKey;
  final List<FlowEmbeddedFont> embeddedFonts;
  final List<FlowBlock> blocks;
  final Set<FlowLayoutFeature> layoutFeatures;

  /// 原文中的图文同段关系，转换为独立图片块后无法从相邻块推断。
  final bool hasMixedImages;

  /// 坐标标注或逐行对照内容依赖原版布局，按普通段落重排会丢失对应关系。
  final bool requiresSpatialLayout;
  final List<FlowInline> inlines;

  /// 轻量目录索引中的字符数，估算分页时无需加载图片和样式。
  final int? estimatedCharacterCount;

  /// EPUB XHTML prepared with its packaged styles and images resolved.
  ///
  /// This is a temporary presentation adapter while EPUB is migrated to
  /// semantic flow blocks. Plain-text chapters leave it unset and render the
  /// lightweight [FlowInline]-based representation directly.
  final String? transitionalHtml;

  /// 当前会话用于版式预览和竖排正文的只读输入。定位仍以规范文本为准，不持久化此字段。
  final String? fixedLayoutHtml;

  bool get hasTransitionalHtml => transitionalHtml != null;
}

/// 仅记录章内位置与显示信息，资源由阅读会话按需核验。
typedef FlowMedia = ({int chapter, int index, bool video, String label});

/// 段内图片的作者尺寸与 SVG 固有视口分开保存。
typedef FlowImageLayout = ({
  FlowLength? width,
  FlowLength? height,
  String alignment,
  String alt,
  double? intrinsicWidth,
  double? intrinsicHeight,
});

enum FlowFloatSide { left, right, center }

enum FlowClear { left, right, both }

/// 图注沿用同一文字块中图片之后的行内内容，保持正文顺序与选区坐标。
typedef FlowFloatLayout = ({
  FlowFloatSide side,
  FlowDirectionalBoxMargin? margin,
  bool figure,
});

class FlowInline {
  const FlowInline({
    required this.text,
    this.emphasized = false,
    this.linkTargetChapterIndex,
    this.imageBytes,
    this.imageMimeType,
    this.imageLayout,
    this.floating,
    this.clear,
    this.table,
    this.strong = false,
    this.fontWeight,
    this.fontStyle,
    this.underlined = false,
    this.struckThrough = false,
    this.decorationLines,
    this.monospace = false,
    this.script = FlowInlineScript.normal,
    this.fontFamily,
    this.fontFamilies,
    this.linkTarget,
    this.formula,
    this.media,
  }) : assert(
         fontWeight == null ||
             fontWeight >= 100 && fontWeight <= 900 && fontWeight % 100 == 0,
       );

  final String text;
  final bool emphasized;

  /// The chapter targeted by an internal EPUB hyperlink, when available.
  final int? linkTargetChapterIndex;

  /// The image referenced by an EPUB spine document, when available.
  final Uint8List? imageBytes;
  final String? imageMimeType;
  final FlowImageLayout? imageLayout;
  final FlowFloatLayout? floating;
  final FlowClear? clear;
  final FlowTable? table;
  final bool strong;

  /// 受控九档 CSS 字重；null 保留旧格式的 strong 呈现。
  final int? fontWeight;

  /// 显式 normal 可覆盖所属块斜体；null 保留旧格式规则。
  final FlowFontStyle? fontStyle;
  final bool underlined;
  final bool struckThrough;

  /// null 保留旧格式布尔规则；显式空集不绘制出版物装饰线。
  final Set<FlowTextDecorationLine>? decorationLines;
  final bool monospace;
  final FlowInlineScript script;
  final String? fontFamily;

  /// null 保留旧规则；空列表重置为应用默认，非空列表是有序出版物字体。
  final List<String>? fontFamilies;
  final FlowLinkTarget? linkTarget;
  final FlowFormula? formula;
  final FlowMedia? media;

  bool get isImage => imageBytes != null || imageLayout != null;
  bool get isTable => table != null;

  String get plainText => isImage || formula != null ? '' : table?.text ?? text;
}

enum FlowInlineScript { normal, superscript, subscript }

enum FlowFontStyle { normal, italic }

enum FlowBlockKind {
  paragraph,
  heading,
  quote,
  preformatted,
  listItem,
  image,
  table,
  divider,
  formula,
  group,
}

enum FlowBlockAlignment { start, center, end, justify, left, right }

/// 列表标记参与正文坐标的方式。
enum FlowListMarkerMode {
  /// 标记属于正文，保留已交付语义格式的坐标规则。
  text,

  /// 标记只作装饰，不参与正文、选文和锚点偏移。
  decoration,
}

sealed class FlowListMarkerPart {
  const FlowListMarkerPart();
}

class FlowListMarkerText extends FlowListMarkerPart {
  const FlowListMarkerText(this.text);
  final String text;
}

class FlowListMarkerRaster extends FlowListMarkerPart {
  const FlowListMarkerRaster(this.bytes);
  final Uint8List bytes;
}

/// 固定一字高的栅格列表装饰；不携带 CSS、路径或框架图像类型。
class FlowListMarkerImage {
  const FlowListMarkerImage({required this.bytes, this.inside = false});
  final Uint8List bytes;
  final bool inside;
}

/// 格式适配器输出的受控内容，正文坐标由 [text] 的顺序拼接得到。
class FlowBlock {
  const FlowBlock.text(
    this.inlines, {
    this.kind = FlowBlockKind.paragraph,
    this.headingLevel = 1,
    this.depth = 0,
    this.marker,
    this.markerSeparator = ' ',
    this.markerMode = FlowListMarkerMode.text,
    this.markerOutside,
    this.markerImage,
    this.markerParts,
    this.alignment,
    this.rightToLeft,
    this.boxKind,
    this.fontWeight,
    this.fontStyle,
    this.fontFamilies,
  }) : assert(
         fontWeight == null ||
             fontWeight >= 100 && fontWeight <= 900 && fontWeight % 100 == 0,
       ),
       assert(
         kind != FlowBlockKind.image &&
             kind != FlowBlockKind.table &&
             kind != FlowBlockKind.divider &&
             kind != FlowBlockKind.formula &&
             kind != FlowBlockKind.group,
       ),
       assert(headingLevel >= 1 && headingLevel <= 6),
       assert(depth >= 0),
       imageBytes = null,
       formula = null,
       imageMediaType = null,
       imageWidth = null,
       imageHeight = null,
       alternativeText = '',
       table = null,
       children = const [],
       background = null,
       padding = null,
       margin = null,
       isListContainer = false,
       decoration = null;

  const FlowBlock.image(
    this.imageBytes, {
    this.alternativeText = '',
    this.imageMediaType,
    this.imageWidth,
    this.imageHeight,
  }) : kind = FlowBlockKind.image,
       children = const [],
       background = null,
       padding = null,
       margin = null,
       boxKind = null,
       isListContainer = false,
       decoration = null,
       inlines = const [],
       headingLevel = 1,
       depth = 0,
       marker = null,
       markerSeparator = ' ',
       markerMode = FlowListMarkerMode.text,
       markerOutside = null,
       fontWeight = null,
       fontStyle = null,
       fontFamilies = null,
       markerImage = null,
       markerParts = null,
       alignment = null,
       rightToLeft = false,
       formula = null,
       table = null;

  const FlowBlock.table(FlowTable value)
    : table = value,
      children = const [],
      background = null,
      padding = null,
      margin = null,
      boxKind = null,
      isListContainer = false,
      decoration = null,
      kind = FlowBlockKind.table,
      inlines = const [],
      headingLevel = 1,
      depth = 0,
      marker = null,
      markerSeparator = ' ',
      markerMode = FlowListMarkerMode.text,
      markerOutside = null,
      fontWeight = null,
      fontStyle = null,
      fontFamilies = null,
      markerImage = null,
      markerParts = null,
      alignment = null,
      rightToLeft = false,
      formula = null,
      imageBytes = null,
      imageMediaType = null,
      imageWidth = null,
      imageHeight = null,
      alternativeText = '';

  const FlowBlock.divider()
    : kind = FlowBlockKind.divider,
      children = const [],
      background = null,
      padding = null,
      margin = null,
      boxKind = null,
      isListContainer = false,
      decoration = null,
      inlines = const [],
      headingLevel = 1,
      depth = 0,
      marker = null,
      markerSeparator = ' ',
      markerMode = FlowListMarkerMode.text,
      markerOutside = null,
      fontWeight = null,
      fontStyle = null,
      fontFamilies = null,
      markerImage = null,
      markerParts = null,
      alignment = null,
      rightToLeft = false,
      formula = null,
      imageBytes = null,
      imageMediaType = null,
      imageWidth = null,
      imageHeight = null,
      alternativeText = '',
      table = null;

  const FlowBlock.formula(FlowFormula value)
    : formula = value,
      children = const [],
      background = null,
      padding = null,
      margin = null,
      boxKind = null,
      isListContainer = false,
      decoration = null,
      kind = FlowBlockKind.formula,
      inlines = const [],
      headingLevel = 1,
      depth = 0,
      marker = null,
      markerSeparator = ' ',
      markerMode = FlowListMarkerMode.text,
      markerOutside = null,
      fontWeight = null,
      fontStyle = null,
      fontFamilies = null,
      markerImage = null,
      markerParts = null,
      alignment = null,
      rightToLeft = false,
      imageBytes = null,
      imageMediaType = null,
      imageWidth = null,
      imageHeight = null,
      alternativeText = '',
      table = null;

  const FlowBlock.group(
    this.children, {
    this.background,
    this.padding,
    this.margin,
    this.boxKind,
    this.isListContainer = false,
    this.decoration,
  }) : kind = FlowBlockKind.group,
       inlines = const [],
       headingLevel = 1,
       depth = 0,
       marker = null,
       markerSeparator = ' ',
       markerMode = FlowListMarkerMode.text,
       markerOutside = null,
       fontWeight = null,
       fontStyle = null,
       fontFamilies = null,
       markerImage = null,
       markerParts = null,
       alignment = null,
       rightToLeft = null,
       imageBytes = null,
       imageMediaType = null,
       imageWidth = null,
       imageHeight = null,
       alternativeText = '',
       table = null,
       formula = null;

  final List<FlowBlock> children;
  final FlowBackgroundImage? background;
  final FlowDirectionalBoxInsets? padding;
  final FlowDirectionalBoxMargin? margin;

  /// 原始块语义（可与引用／列表文字样式不同）；避免重复应用默认外边距。
  final FlowBlockKind? boxKind;

  /// 完整块样式投影保留的 ol／ul 盒，取代文本深度的累计缩进。
  final bool isListContainer;
  final FlowDirectionalBoxDecoration? decoration;
  final FlowBlockKind kind;
  final int? fontWeight;
  final FlowFontStyle? fontStyle;
  final List<String>? fontFamilies;
  final List<FlowInline> inlines;
  final int headingLevel;
  final int depth;
  final String? marker;

  /// 旧标记使用空格；完整自定义后缀已在 marker 内时为空。
  final String markerSeparator;

  /// 标记的坐标归属；默认保留已交付语义格式的版本 1 正文。
  final FlowListMarkerMode markerMode;

  /// null 保留既有缺省布局，显式位置由新投影模式声明。
  final bool? markerOutside;

  /// 仅在装饰标记模式下呈现，旧格式的标记正文保持不变。
  final FlowListMarkerImage? markerImage;
  /// 正文之外的文字／本地栅格混合标记；null 沿用文字或单图像路径。
  final List<FlowListMarkerPart>? markerParts;
  final FlowBlockAlignment? alignment;
  final bool? rightToLeft;
  final Uint8List? imageBytes;
  final String? imageMediaType;
  final double? imageWidth;
  final double? imageHeight;
  final String alternativeText;
  final FlowTable? table;
  final FlowFormula? formula;

  String get text => switch (kind) {
    FlowBlockKind.image || FlowBlockKind.divider || FlowBlockKind.formula => '',
    FlowBlockKind.table => table!.text,
    FlowBlockKind.group => flowBlocksText(children),
    _ =>
      '${marker == null || markerMode == FlowListMarkerMode.decoration ? '' : '$marker$markerSeparator'}${inlines.map((run) => run.plainText).join()}',
  };
}

String flowBlocksText(List<FlowBlock> blocks) =>
    blocks.map((block) => block.text).join('\n');

/// A reflowable table extracted from an EPUB spine document.
enum FlowTableCellVerticalAlignment { top, middle, bottom, baseline }

class FlowTableCellStyle {
  const FlowTableCellStyle({
    this.padding,
    this.decoration,
    this.background,
    this.alignment,
    this.rightToLeft,
    this.verticalAlignment = FlowTableCellVerticalAlignment.middle,
    this.hideEmptyDecoration = false,
    this.minimumHeight,
    this.minimumWidth,
  });
  final FlowDirectionalBoxInsets? padding;
  final FlowDirectionalBoxDecoration? decoration;
  final FlowBackgroundImage? background;
  final FlowBlockAlignment? alignment;
  final bool? rightToLeft;
  final FlowTableCellVerticalAlignment verticalAlignment;

  /// 仅当 empty-cells 为 hide 且所属单元格没有可见流内容时为真。
  final bool hideEmptyDecoration;

  /// 内容盒最小高度；内边距和实际边框另计，null 为自动。
  final FlowLength? minimumHeight;

  /// 内容盒最小宽度；内边距和实际边框另计，null 为自动。
  final FlowLength? minimumWidth;
}

class FlowTableSpacing {
  const FlowTableSpacing({
    this.horizontal = const FlowLength(0),
    this.vertical = const FlowLength(0),
  });
  final FlowLength horizontal;
  final FlowLength vertical;
}

class FlowTableCellSpan {
  const FlowTableCellSpan({this.columnSpan = 1, this.rowSpan = 1})
    : assert(columnSpan > 0 && columnSpan <= 1000),
      assert(rowSpan >= 0 && rowSpan <= 65534);
  final int columnSpan;

  /// 零表示延伸至所属行组的末尾，不能提前当成一行或跨过下一行组。
  final int rowSpan;
}

class FlowTableRowLayout {
  const FlowTableRowLayout({
    required this.group,
    required this.sourceIndex,
    required this.cells,
    this.decoration,
    this.minimumHeight,
  });
  final int group;

  /// 对应正文 rows 的索引；空 tr 不增加正文行，但保留布局行。
  final int? sourceIndex;
  final List<FlowTableCellSpan> cells;
  final FlowDirectionalBoxDecoration? decoration;

  /// null 为自动行高；内容和跨行单元格仍可将行撑高。
  final FlowLength? minimumHeight;
}

/// 列、列组或行组的实际逻辑轨道范围，不为 span 展开重复对象。
class FlowTableTrackLayout {
  const FlowTableTrackLayout({
    required this.start,
    required this.span,
    this.decoration,
    this.minimumWidth,
  }) : assert(start >= 0),
       assert(span > 0);
  final int start;
  final int span;
  final FlowDirectionalBoxDecoration? decoration;

  /// 列宽；属于列组时，为未指定宽度的各列提供缺省值。
  final FlowLength? minimumWidth;
}

class FlowTable {
  const FlowTable({
    required this.rows,
    this.cellInlines = const [],
    this.cellStyles = const [],
    this.rightToLeft,
    this.spacing,
    this.rowLayout = const [],
    this.collapsedBorders = false,
    this.decoration,
    this.declaredColumns = 0,
    this.columnLayout = const [],
    this.columnGroups = const [],
    this.rowGroups = const [],
    this.background,
  });

  final List<List<String>> rows;
  final List<List<List<FlowInline>>> cellInlines;
  final List<List<FlowTableCellStyle>> cellStyles;
  final bool? rightToLeft;

  /// null 表示旧格式未提供 CSS 间距，完整样式投影提供计算值。
  final FlowTableSpacing? spacing;
  final List<FlowTableRowLayout> rowLayout;
  final bool collapsedBorders;
  final FlowDirectionalBoxDecoration? decoration;
  final int declaredColumns;
  final List<FlowTableTrackLayout> columnLayout;
  final List<FlowTableTrackLayout> columnGroups;
  final List<FlowTableTrackLayout> rowGroups;
  final FlowBackgroundImage? background;

  String get text => rows.map((row) => row.join('\t')).join('\n');
}

class FlowEmbeddedFont {
  const FlowEmbeddedFont({required this.family, required this.faces});
  final String family;
  final List<Uint8List> faces;
}
