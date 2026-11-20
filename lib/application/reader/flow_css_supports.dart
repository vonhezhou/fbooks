import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_printer.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_image_value.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:fbooks/application/reader/flow_css_supports_source.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_numeric_terms.dart';

/// 值已经通过共享打印器规范化（例如命名色转十六进制），不包含 !important。
typedef FlowCssSupportsDeclaration = bool? Function(
  String property,
  String value,
);

class _RestoreSupportsProperties extends css.Visitor {
  _RestoreSupportsProperties(this.names, this.values);
  final Map<int, String> names;
  final Map<int, String> values;

  @override
  void visitIdentifier(css.Identifier node) {
    if (names[node.span?.start.offset] case final name?) node.name = name;
  }

  @override
  void visitLiteralTerm(css.LiteralTerm node) {
    if (values[node.span?.start.offset] case final value?) {
      node.text = serializeFlowCssIdentifier(value);
      node.value = node.text;
    }
  }
}

({
  String text,
  Map<int, String> names,
  Map<int, String> values,
  Map<int, FlowCssProtectedNumericToken> numericTokens,
})
_maskSupportsProperties(String source) {
  final output = StringBuffer();
  final names = <int, String>{};
  final values = <int, String>{};
  final numericTokens = <int, FlowCssProtectedNumericToken>{};
  var copied = 0;
  var depth = 0;
  var valueDepth = -1;
  for (var i = 0; i < source.length; i++) {
    final char = source[i];
    if (source.startsWith('/*', i)) {
      final end = source.indexOf('*/', i + 2);
      if (end < 0) break;
      i = end + 1;
    } else if (char == '"' || char == "'") {
      final quote = char;
      for (i++; i < source.length; i++) {
        if (source[i] == r'\') {
          i++;
        } else if (source[i] == quote) {
          break;
        }
      }
    } else if (char == r'\') {
      i++;
    } else if ((depth == valueDepth
            ? consumeFlowCssProtectedNumericToken(source, i)
            : null)
        case final token?) {
      output.write(source.substring(copied, i));
      output.write(' ');
      numericTokens[output.length + '@supports '.length] = token;
      output.write(token.placeholder);
      copied = token.end;
      i = token.end - 1;
    } else if (char == ')') {
      if (depth == valueDepth) valueDepth = -1;
      depth--;
    } else if (char == '(') {
      depth++;
      final start = skipFlowCssSpace(source, i + 1);
      final property = consumeFlowCssIdentifier(source, start);
      final name = property?.value.toLowerCase();
      if (property != null) {
        final colon = skipFlowCssSpace(source, property.end);
        if (colon < source.length && source[colon] == ':') valueDepth = depth;
      }
      if (name != 'font-weight' && name != 'text-decoration-line') continue;
      final end = skipFlowCssSpace(source, property!.end);
      if (end >= source.length || source[end] != ':') continue;
      if (name == 'text-decoration-line') {
        // csslib 会拆坏转义关键词；只保护顶层标识符，字符串和函数仍由原语法校验。
        // 按源码位置恢复，作者恰好使用的占位同名值不能被替换。
        var position = skipFlowCssSpace(source, end + 1);
        while (position < source.length) {
          final token = consumeFlowCssIdentifier(source, position);
          if (token == null ||
              token.end < source.length && source[token.end] == '(') {
            break;
          }
          if (source.substring(position, token.end).contains(r'\')) {
            output.write(source.substring(copied, position));
            values[output.length + '@supports '.length] = token.value;
            output.write('fbooks-supports-line-${values.length}');
            copied = token.end;
          }
          position = skipFlowCssSpace(source, token.end);
        }
        i = position - 1;
        continue;
      }
      output.write(source.substring(copied, start));
      // @supports 前缀占十个字符；按位置恢复，不误认作者碰巧使用的同名属性。
      names[output.length + '@supports '.length] = 'font-weight';
      output.write('fbooks-supports-weight-${names.length}');
      copied = property.end;
      i = property.end - 1;
    }
  }
  output.write(source.substring(copied));
  return (
    text: output.toString(),
    names: names,
    values: values,
    numericTokens: numericTokens,
  );
}

/// 声明能力由调用方提供；这里只处理解析器能够表示的条件布尔结构。
bool flowCssSupportsConditionApplies(
  css.SupportsCondition? condition, {
  required FlowCssSupportsDeclaration supportsDeclaration,
}) =>
    _conditionValue(condition, supportsDeclaration: supportsDeclaration) ??
    false;

bool? _conditionValue(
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

  return evaluate(condition, 0);
}

bool flowCssSupportsApplies(
  String source, {
  required FlowCssSupportsDeclaration supportsDeclaration,
}) =>
    evaluateFlowCssSupportsSource(
      source,
      declaration: (value) =>
          _declarationValue(value, supportsDeclaration: supportsDeclaration),
      feature: (name, argument) => name.toLowerCase() == 'selector'
          ? flowCssSupportsSelector(argument)
          : false,
    ) ??
    false;

bool? _declarationValue(
  String source, {
  required FlowCssSupportsDeclaration supportsDeclaration,
}) {
  if (source.length > 65536) return null;
  final opening = skipFlowCssSpace(source, 0);
  var closing = source.lastIndexOf(')');
  if (opening < source.length && source[opening] == '(' && closing > opening) {
    final priority = splitFlowCssDeclarationPriority(
      source.substring(opening + 1, closing),
    );
    if (priority.important) {
      source =
          '${source.substring(0, opening + 1)}${priority.value}!important${source.substring(closing)}';
      closing = source.lastIndexOf(')');
    }
  }
  if (opening < source.length && source[opening] == '(' && closing > opening) {
    final property = consumeFlowCssIdentifier(
      source,
      skipFlowCssSpace(source, opening + 1),
    );
    final colon = property == null
        ? -1
        : skipFlowCssSpace(source, property.end);
    if (property != null && colon < closing && source[colon] == ':') {
      final name = property.value.toLowerCase();
      final rawValue = source.substring(colon + 1, closing);
      if (name == 'direction') {
        final value = splitFlowCssDeclarationPriority(rawValue).value;
        // 普通解析前已按完整标识符规范化，查询也须避开依赖的转义／trim 恢复。
        if (parseFlowCssIdentifier(value) != null) {
          return supportsDeclaration(name, value);
        }
      }
      if (name == 'font-weight') {
        final value = splitFlowCssDeclarationPriority(rawValue).value;
        // 原始简单值保留非 CSS 空白，不能由打印时的 trim 变成合法字重。
        final identifier = parseFlowCssIdentifier(value);
        if (identifier != null) {
          return supportsDeclaration(
            name,
            serializeFlowCssIdentifier(identifier),
          );
        }
        if (!RegExp(r'''[\("';{}]''').hasMatch(value)) {
          final number = parseFlowCssNumber(value);
          return supportsDeclaration(
            name,
            (number != null && value.toLowerCase().contains('e')
                    ? number.toString()
                    : null) ??
                value,
          );
        }
      } else if (isFlowCssSimpleLengthProperty(name)) {
        final inspected = inspectFlowCssSimpleLengthValue(rawValue);
        if (inspected?.valid == false) {
          return supportsDeclaration(name, inspected!.value);
        }
      }
    }
  }
  css.SupportsCondition? condition;
  try {
    final masked = _maskSupportsProperties(
      normalizeFlowCssImageFunctions(source),
    );
    final errors = <css.Message>[];
    final sheet = css.parse('@supports ${masked.text} {}', errors: errors);
    if (errors.isNotEmpty || sheet.topLevels.length != 1) return null;
    final rule = sheet.topLevels.single;
    if (rule is! css.SupportsDirective) return null;
    rule.visit(_RestoreSupportsProperties(masked.names, masked.values));
    rule.visit(FlowCssImageTermNormalizer());
    rule.visit(FlowCssNumericTermNormalizer(tokens: masked.numericTokens));
    condition = rule.condition;
    if (!_separatedOperators(condition)) return null;
  } catch (_) {
    return null;
  }
  return _conditionValue(condition, supportsDeclaration: supportsDeclaration);
}

bool _separatedOperators(css.SupportsCondition? root) {
  var work = 0;
  bool separated(String text, String expected) {
    final token = consumeFlowCssIdentifier(text, skipFlowCssSpace(text, 0));
    if (token == null || token.value.toLowerCase() != expected) return false;
    final end = skipFlowCssSpace(text, token.end);
    return end > token.end && end == text.length;
  }

  bool check(css.SupportsCondition? node, int depth) {
    if (node == null || depth > 64 || ++work > 4096) return false;
    if (node is css.SupportsConditionInParens) {
      return node.condition is css.Declaration ||
          node.condition is css.SupportsCondition &&
              check(node.condition as css.SupportsCondition, depth + 1);
    }
    if (node is css.SupportsNegation) {
      final end = node.condition.span.start.offset - node.span.start.offset;
      return end >= 0 &&
          end <= node.span.text.length &&
          separated(node.span.text.substring(0, end), 'not') &&
          check(node.condition, depth + 1);
    }
    final children = switch (node) {
      css.SupportsConjunction() => node.conditions,
      css.SupportsDisjunction() => node.conditions,
      _ => const <css.SupportsConditionInParens>[],
    };
    if (children.isEmpty || children.length > 4096) return false;
    for (var index = 0; index < children.length; index++) {
      if (!check(children[index], depth + 1)) return false;
      if (index == 0) continue;
      final from = children[index - 1].span.end.offset - node.span.start.offset;
      final to = children[index].span.start.offset - node.span.start.offset;
      if (from < 0 ||
          to < from ||
          to > node.span.text.length ||
          !separated(
            node.span.text.substring(from, to),
            node is css.SupportsConjunction ? 'and' : 'or',
          )) {
        return false;
      }
    }
    return true;
  }

  return check(root, 0);
}

/// csslib 可从损坏规则恢复 AST；应用组之前仍需校验完整条件和块起点。
bool flowCssSupportsDirectiveApplies(
  css.SupportsDirective rule, {
  required FlowCssSupportsDeclaration supportsDeclaration,
}) {
  final span = rule.span;
  final condition = rule.condition;
  if (condition == null) return false;
  final end = condition.span.end.offset - span.start.offset;
  if (end < 0 || end > span.text.length) return false;
  final block = skipFlowCssSpace(span.text, end);
  return block < span.text.length &&
      span.text[block] == '{' &&
      flowCssSupportsApplies(
        condition.span.text,
        supportsDeclaration: supportsDeclaration,
      );
}
