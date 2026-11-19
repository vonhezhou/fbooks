import 'package:fbooks/application/reader/flow_css_font_family_value.dart';
import 'package:fbooks/application/reader/flow_css_font_style_value.dart';
import 'package:fbooks/application/reader/flow_css_font_weight_value.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_table_value.dart';
import 'package:fbooks/application/reader/flow_css_box_edge_value.dart';
import 'package:fbooks/application/reader/flow_css_decoration_value.dart';
import 'package:fbooks/application/reader/flow_css_presentation_value.dart';
import 'package:fbooks/application/reader/flow_counter_style_name.dart';
import 'package:fbooks/application/reader/flow_css_text_decoration_value.dart';
import 'package:fbooks/application/reader/flow_css_background_geometry.dart';
import 'package:fbooks/application/reader/flow_css_image_value.dart';
import 'package:fbooks/application/reader/flow_css_background_value.dart';

const _edges = [
  'top',
  'right',
  'bottom',
  'left',
  'inline-start',
  'inline-end',
  'block-start',
  'block-end',
];
final _boxEdges = {
  for (final family in ['padding', 'margin']) ...[
    family,
    '$family-inline',
    '$family-block',
    for (final edge in _edges) '$family-$edge',
  ],
};
final _decorations = {
  'background-color',
  for (final base in [
    'border',
    'border-inline',
    'border-block',
    for (final edge in _edges) 'border-$edge',
  ]) ...[
    base,
    for (final part in ['width', 'style', 'color']) '$base-$part',
  ],
};

/// null 表示尚未评估该属性，不能当作“已确认不支持”反转其条件。
/// 只有实际解析器共用的声明规则进入此表；未评估的条件组保持忽略。
/// value 与级联回调一样经过 FlowCssPrinter 规范化；原始条件用源码入口解析。
bool? flowCssDeclarationSupport(String property, String value) {
  final name = property.startsWith('--') ? property : property.toLowerCase();
  if (flowCssBackgroundGeometryProperties.contains(name)) {
    return flowCssBackgroundGeometrySupport(name, value);
  }
  if (_boxEdges.contains(name)) {
    final margin = name == 'margin' || name.startsWith('margin-');
    return expandFlowCssBoxEdgeDeclaration(
      name,
      value,
      property: margin ? 'margin' : 'padding',
      allowNegative: margin,
      allowAuto: margin,
    ).isNotEmpty;
  }
  if (_decorations.contains(name)) {
    return expandFlowCssDecorationDeclaration(name, value).isNotEmpty;
  }
  if (name == 'text-decoration-line') {
    return expandFlowCssTextDecorationDeclaration(name, value).isNotEmpty;
  }
  if (const {
    'direction',
    'text-align',
    'vertical-align',
    ...flowCssListStyleProperties,
    'list-style',
  }.contains(name)) {
    return expandFlowCssPresentationDeclarations(
      name,
      value,
      counterName: parseFlowCounterStyleName,
    ).isNotEmpty;
  }
  final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
  final global = const {'initial', 'inherit', 'unset'}.contains(keyword);
  return switch (name) {
    'background' => parseFlowCssBackgroundShorthand(value).supported,
    'background-image' =>
      global || keyword == 'none' || parseFlowCssImageReference(value) != null,
    'font-weight' => parseFlowCssFontWeight(value) != null,
    'font-style' => parseFlowCssFontStyle(value) != null,
    'font-family' => global || parseFlowCssFontFamilies(value) != null,
    'border-collapse' => parseFlowCssTableBorderModel(value) != null,
    'empty-cells' => parseFlowCssEmptyCells(value) != null,
    'border-spacing' => global || parseFlowCssTableSpacing(value) != null,
    _ => null,
  };
}
