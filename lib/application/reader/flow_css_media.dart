import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';

/// 只求值不依赖视口的媒体类型；带特征的查询尚未承载，不能反转成真。
bool flowCssMediaQueryApplies(css.MediaQuery query) {
  if (!query.hasMediaType || query.expressions.isNotEmpty) return false;
  if (query.hasUnary && !const {'NOT', 'ONLY'}.contains(query.unary)) {
    return false;
  }
  final source = query.span.text;
  var token = consumeFlowCssIdentifier(source, skipFlowCssSpace(source, 0));
  if (token == null) return false;
  if (const {'not', 'only'}.contains(token.value.toLowerCase())) {
    token = consumeFlowCssIdentifier(
      source,
      skipFlowCssSpace(source, token.end),
    );
    if (token == null) return false;
  }
  if (skipFlowCssSpace(source, token.end) != source.length) return false;
  final matches = const {
    'all',
    'screen',
  }.contains(query.mediaType.toLowerCase());
  return query.hasUnary && query.unary == 'NOT' ? !matches : matches;
}

bool flowCssMediaApplies(String source) {
  if (source.trim().isEmpty) return true;
  try {
    final errors = <css.Message>[];
    final sheet = css.parse('@media $source {}', errors: errors);
    if (errors.isNotEmpty || sheet.topLevels.length != 1) return false;
    final rule = sheet.topLevels.single;
    return rule is css.MediaDirective &&
        rule.mediaQueries.any(flowCssMediaQueryApplies);
  } catch (_) {
    // 可选媒体属性损坏不能阻塞正文。
    return false;
  }
}

/// 展开匹配的媒体及已评估 supports 组，未知能力保持忽略并保留文档顺序。
/// 嵌套 @import 不合法，不得因为展开而获得顶层导入权限。
Iterable<css.TreeNode> flowCssScreenRules(
  Iterable<css.TreeNode> rules, {
  int depth = 0,
}) sync* {
  if (depth > 64) return;
  for (final rule in rules) {
    if (rule is FlowCssSupportsRule) {
      if (flowCssSupportsApplies(
        rule.conditionText,
        supportsDeclaration: flowCssDeclarationSupport,
      )) {
        yield* flowCssScreenRules(rule.rules, depth: depth + 1);
      }
    } else if (rule is FlowCssMediaRule) {
      // 空 media 属性采用默认屏幕；空 @media 头不是合法查询。
      if (rule.conditionText.isNotEmpty &&
          flowCssMediaApplies(rule.conditionText)) {
        yield* flowCssScreenRules(rule.rules, depth: depth + 1);
      }
    } else if (rule is css.MediaDirective) {
      if (rule.mediaQueries.any(flowCssMediaQueryApplies)) {
        yield* flowCssScreenRules(rule.rules, depth: depth + 1);
      }
    } else if (rule is css.SupportsDirective) {
      if (flowCssSupportsDirectiveApplies(
        rule,
        supportsDeclaration: flowCssDeclarationSupport,
      )) {
        yield* flowCssScreenRules(rule.groupRuleBody, depth: depth + 1);
      }
    } else if (rule is! css.ImportDirective || depth == 0) {
      yield rule;
    }
  }
}
