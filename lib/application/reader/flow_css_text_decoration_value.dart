import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_color.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_printer.dart';

const _globals = {'initial', 'inherit', 'unset'};
const _lines = {'none', 'underline', 'overline', 'line-through', 'blink'};
const _styles = {'solid', 'double', 'dotted', 'dashed', 'wavy'};

Map<String, String> expandFlowCssTextDecorationDeclaration(
  String property,
  String value,
) {
  if (property != 'text-decoration' && property != 'text-decoration-line') {
    return const {};
  }
  final global = parseFlowCssIdentifier(value)?.toLowerCase();
  if (_globals.contains(global)) return {'text-decoration-line': global!};
  final sheet = parseFlowCssStyleSheet('fbooks{$property:$value}');
  if (sheet.topLevels.length != 1 || sheet.topLevels.single is! css.RuleSet) {
    return const {};
  }
  final rule = sheet.topLevels.single as css.RuleSet;
  if (rule.declarationGroup.declarations.length != 1) return const {};
  final declaration = rule.declarationGroup.declarations.single;
  if (declaration is! css.Declaration ||
      declaration.expression is! css.Expressions) {
    return const {};
  }
  final terms = (declaration.expression as css.Expressions).expressions;
  if (terms.isEmpty) return const {};
  final lines = <String>{};
  var style = false;
  var color = false;
  for (final term in terms) {
    final printer = FlowCssPrinter();
    term.visit(printer);
    final text = printer.toString().trim();
    final keyword = parseFlowCssIdentifier(text)?.toLowerCase();
    if (_lines.contains(keyword)) {
      if (!lines.add(keyword!)) return const {};
    } else if (property == 'text-decoration' && _styles.contains(keyword)) {
      if (style) return const {};
      style = true;
    } else if (property == 'text-decoration' &&
        parseFlowCssColor(text) != null) {
      if (color) return const {};
      color = true;
    } else {
      return const {};
    }
  }
  if (lines.length > 1 && lines.contains('none')) return const {};
  return {'text-decoration-line': lines.isEmpty ? 'none' : lines.join(' ')};
}
