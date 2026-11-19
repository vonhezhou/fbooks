import 'package:fbooks/application/reader/flow_css_font_family_value.dart';
import 'package:fbooks/application/reader/flow_css_font_style_value.dart';
import 'package:fbooks/application/reader/flow_css_font_weight_value.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_table_value.dart';

/// null 表示尚未评估该属性，不能当作“已确认不支持”反转其条件。
/// 只有实际解析器共用的声明规则进入此表；当前尚未连接条件组。
bool? flowCssDeclarationSupport(String property, String value) {
  final name = property.startsWith('--') ? property : property.toLowerCase();
  final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
  final global = const {'initial', 'inherit', 'unset'}.contains(keyword);
  return switch (name) {
    'font-weight' => parseFlowCssFontWeight(value) != null,
    'font-style' => parseFlowCssFontStyle(value) != null,
    'font-family' => global || parseFlowCssFontFamilies(value) != null,
    'border-collapse' => parseFlowCssTableBorderModel(value) != null,
    'empty-cells' => parseFlowCssEmptyCells(value) != null,
    'border-spacing' => global || parseFlowCssTableSpacing(value) != null,
    _ => null,
  };
}
