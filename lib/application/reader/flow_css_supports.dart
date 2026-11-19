import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';

/// 值已经通过共享打印器规范化（例如命名色转十六进制），不包含 !important。
typedef FlowCssSupportsDeclaration = bool? Function(
  String property,
  String value,
);

/// 声明能力由调用方提供；这里只处理解析器能够表示的条件布尔结构。
bool flowCssSupportsConditionApplies(
  css.SupportsCondition? condition, {
  required FlowCssSupportsDeclaration supportsDeclaration,
}) {
  var work = 0;
  bool? evaluate(css.TreeNode? node, int depth) {
    if (++work > 4096 || depth > 64 || node == null) return null;
    if (node is css.SupportsConditionInParens) {
      final child = node.condition;
      if (child is css.Declaration) {
        final property = parseFlowCssIdentifier(child.property);
        if (property == null || child.expression == null) return null;
        final printer = FlowCssPrinter();
        child.expression!.visit(printer);
        // !important 不改变被测试声明的有效性，不交给能力判定。
        return supportsDeclaration(
          property.startsWith('--') ? property : property.toLowerCase(),
          printer.toString().trim(),
        );
      }
      return child is css.SupportsCondition ? evaluate(child, depth + 1) : null;
    }
    if (node is css.SupportsNegation) {
      final result = evaluate(node.condition, depth + 1);
      return result == null ? null : !result;
    }
    final List<css.SupportsConditionInParens> children;
    final bool conjunction;
    if (node is css.SupportsConjunction) {
      children = node.conditions;
      conjunction = true;
    } else if (node is css.SupportsDisjunction) {
      children = node.conditions;
      conjunction = false;
    } else {
      return null;
    }
    if (children.isEmpty || children.length > 4096) return null;
    var result = conjunction;
    for (final child in children) {
      final value = evaluate(child, depth + 1);
      // 先验证完整结构，畸形分支不能因短路而被忽略或经 not 反转成真。
      if (value == null) return null;
      result = conjunction ? result && value : result || value;
    }
    return result;
  }

  return evaluate(condition, 0) ?? false;
}

bool flowCssSupportsApplies(
  String source, {
  required FlowCssSupportsDeclaration supportsDeclaration,
}) {
  if (source.length > 65536) return false;
  css.SupportsCondition? condition;
  try {
    final errors = <css.Message>[];
    final sheet = css.parse('@supports $source {}', errors: errors);
    if (errors.isNotEmpty || sheet.topLevels.length != 1) return false;
    final rule = sheet.topLevels.single;
    if (rule is! css.SupportsDirective) return false;
    condition = rule.condition;
  } catch (_) {
    return false;
  }
  return flowCssSupportsConditionApplies(
    condition,
    supportsDeclaration: supportsDeclaration,
  );
}
