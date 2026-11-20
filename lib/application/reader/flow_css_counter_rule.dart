import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';
import 'package:fbooks/application/reader/flow_css_font_weight_value.dart';
import 'package:fbooks/application/reader/flow_css_direction_value.dart';
import 'package:fbooks/application/reader/flow_css_image_value.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_numeric_terms.dart';

final _rawNonPrintable = RegExp(r'[\x01-\x08\x0b\x0e-\x1f\x7f]');
final _stringNewline = RegExp(r'[\r\n\f]');
const _blockRules = {'media', 'supports', 'font-face', 'counter-style'};
const _statementRules = {..._blockRules, 'import', 'namespace', 'charset'};

enum _DeclarationContext { none, style, descriptor }

/// csslib 尚未识别 @counter-style；借用其声明解析，保留独立的规则身份。
class FlowCssCounterStyleRule extends css.RuleSet {
  FlowCssCounterStyleRule(this.name, css.RuleSet rule)
    : super(rule.selectorGroup, rule.declarationGroup, rule.span);

  final String name;

  @override
  FlowCssCounterStyleRule clone() =>
      FlowCssCounterStyleRule(name, super.clone());
}

/// 借用 media 的可靠组边界，原始条件单独求值，避免损坏 supports 头泄漏内部规则。
class FlowCssSupportsRule extends css.MediaDirective {
  FlowCssSupportsRule(this.conditionText, css.MediaDirective rule)
    : super(rule.mediaQueries, rule.rules, rule.span);
  final String conditionText;
  @override
  FlowCssSupportsRule clone() =>
      FlowCssSupportsRule(conditionText, super.clone());
}

/// 媒体头与条件组分开保留，损坏查询不能破坏后续规则边界。
class FlowCssMediaRule extends css.MediaDirective {
  FlowCssMediaRule(this.conditionText, css.MediaDirective rule)
    : super(rule.mediaQueries, rule.rules, rule.span);
  final String conditionText;
  @override
  FlowCssMediaRule clone() => FlowCssMediaRule(conditionText, super.clone());
}

({int end, bool block}) _conditionalHeaderEnd(String source, int start) {
  final stack = <String>[];
  const pairs = {')': '(', ']': '[', '}': '{'};
  for (var i = start; i < source.length; i++) {
    final char = source[i];
    if (source.startsWith('/*', i)) {
      final end = source.indexOf('*/', i + 2);
      if (end < 0) break;
      i = end + 1;
    } else if (char == '"' || char == "'") {
      final end = consumeFlowCssStringEnd(source, i, limit: source.length);
      if (end == null) {
        break;
      }
      i = end - 1;
    } else if (char == r'\') {
      i++;
    } else if (stack.isEmpty && (char == '{' || char == ';')) {
      return (end: i, block: char == '{');
    } else if (const {'(', '[', '{'}.contains(char)) {
      stack.add(char);
    } else if (stack.isNotEmpty && pairs[char] == stack.last) {
      stack.removeLast();
    }
  }
  return (end: source.length, block: false);
}

const _counterDescriptors = {
  'system',
  'fallback',
  'symbols',
  'additive-symbols',
  'negative',
  'prefix',
  'suffix',
  'pad',
  'range',
};

({String value, int end})? _valueIdentifier(
  String source,
  int start,
  bool enabled,
) => enabled ? consumeFlowCssIdentifier(source, start) : null;

class _RestoreIdentifiers extends css.Visitor {
  _RestoreIdentifiers(this.names, this.fontDeclarations);
  final Map<int, String> names;
  final Set<int> fontDeclarations;

  @override
  void visitDeclarationGroup(css.DeclarationGroup node) {
    for (var i = 0; i < node.declarations.length; i++) {
      final declaration = node.declarations[i];
      if (declaration is css.Declaration &&
          fontDeclarations.contains(declaration.span.start.offset)) {
        node.declarations[i] = css.Declaration(
          css.Identifier('font', declaration.span),
          declaration.expression,
          null,
          declaration.span,
          important: declaration.important,
        );
      }
    }
    super.visitDeclarationGroup(node);
  }

  @override
  void visitLiteralTerm(css.LiteralTerm node) {
    final name = names[node.span?.start.offset];
    if (name == null) return;
    node.text = serializeFlowCssIdentifier(name);
    node.value = node.text;
  }
}

// 找到声明的真正结束符；遇到下一级规则头则不把伪类选择器误认为声明。
int? _declarationValueEnd(String source, int start) {
  var parentheses = 0;
  for (var i = start; i < source.length; i++) {
    final char = source[i];
    if (char == '/' && i + 1 < source.length && source[i + 1] == '*') {
      final end = source.indexOf('*/', i + 2);
      if (end < 0) return source.length;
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
    } else if (char == '(') {
      parentheses++;
    } else if (char == ')') {
      if (parentheses > 0) parentheses--;
    } else if (parentheses == 0) {
      if (char == '{') return null;
      if (char == ';' || char == '}') return i;
    }
  }
  return source.length;
}

bool _hasRawNonPrintable(String source, int start, int end) {
  for (var index = start; index < end; index++) {
    if (source.startsWith('/*', index)) {
      final close = source.indexOf('*/', index + 2);
      if (close < 0 || close >= end) return false;
      index = close + 1;
    } else if (source[index] == '"' || source[index] == "'") {
      final close = consumeFlowCssStringEnd(source, index, limit: end);
      if (close == null) return false;
      index = close - 1;
    } else if (source[index] == r'\') {
      index++;
    } else {
      final code = source.codeUnitAt(index);
      if (code >= 1 && code <= 8 ||
          code == 11 ||
          code >= 14 && code <= 31 ||
          code == 127) {
        return true;
      }
    }
  }
  return false;
}

String? _directiveName(String source, int start, int end) {
  final head = skipFlowCssSpace(source, start);
  if (head >= end || source[head] != '@') return null;
  final keyword = consumeFlowCssIdentifier(source, head + 1);
  return keyword == null ? null : flowCssAsciiLowercase(keyword.value);
}

// 在 token 保护前恢复完整规则；未知 at-rule 不能成为变量节点或吞掉后续样式。
String _recoverFlowCssRules(String source) {
  final hasRaw = _rawNonPrintable.hasMatch(source);
  if (!hasRaw &&
      !source.contains('@') &&
      !source.contains('!') &&
      !((source.contains('"') || source.contains("'")) &&
          source.contains(_stringNewline))) {
    return source;
  }
  final output = StringBuffer();
  final ruleLists = <bool>[true];
  final declarationContexts = <_DeclarationContext>[_DeclarationContext.none];
  final starts = <int>[0];
  final badStrings = <bool>[false];
  var copied = 0;
  var parentheses = 0;
  var brackets = 0;
  int? discardedStart;
  var discardedDepth = 0;
  void normalizeDeclaration(int start, int end) {
    if (declarationContexts.last == _DeclarationContext.none ||
        badStrings.last ||
        discardedStart != null ||
        _directiveName(source, start, end) != null) {
      return;
    }
    final raw = source.substring(start, end);
    if (!raw.contains('!')) return;
    final priority = splitFlowCssDeclarationPriority(raw);
    if (!priority.important) return;
    // 描述符不参与级联；重要声明无效，不能覆盖前值或触发资源读取。
    final normalized =
        declarationContexts.last == _DeclarationContext.descriptor
        ? ''
        : '${priority.value}!important';
    if (normalized == raw) return;
    output.write(source.substring(copied, start));
    output.write(normalized);
    copied = end;
  }

  for (var index = 0; index < source.length; index++) {
    final char = source[index];
    if (source.startsWith('/*', index)) {
      final close = source.indexOf('*/', index + 2);
      if (close < 0) break;
      index = close + 1;
    } else if (char == '"' || char == "'") {
      final token = consumeFlowCssStringToken(
        source,
        index,
        limit: source.length,
      );
      if (token == null) return source;
      if (!token.valid) badStrings[badStrings.length - 1] = true;
      index = token.end - 1;
    } else if (consumeFlowCssIdentifier(source, index) case final identifier?) {
      if (flowCssAsciiLowercase(identifier.value) == 'url' &&
          identifier.end < source.length &&
          source[identifier.end] == '(') {
        final end = consumeFlowCssUrlEnd(source, identifier.end + 1);
        // 损坏 URL 留给逐 token 恢复，不能跳过其中的坏字符串及后续声明。
        index = (end ?? identifier.end) - 1;
      } else {
        index = identifier.end - 1;
      }
    } else if (char == r'\') {
      index++;
    } else if (char == '(') {
      parentheses++;
    } else if (char == ')') {
      if (parentheses > 0) parentheses--;
    } else if (char == '[') {
      brackets++;
    } else if (char == ']') {
      if (brackets > 0) brackets--;
    } else if (parentheses == 0 && brackets == 0 && char == '{') {
      final start = starts.last;
      final directive = _directiveName(source, start, index);
      final group =
          ruleLists.last && const {'media', 'supports'}.contains(directive);
      final invalid =
          badStrings.last ||
          (directive == null
              ? hasRaw &&
                    ruleLists.last &&
                    _hasRawNonPrintable(source, start, index)
              : !_blockRules.contains(directive) ||
                    hasRaw &&
                        const {
                          'font-face',
                          'counter-style',
                        }.contains(directive) &&
                        _hasRawNonPrintable(source, start, index));
      if (discardedStart == null && invalid) {
        discardedStart = start;
        discardedDepth = ruleLists.length + 1;
      }
      declarationContexts.add(switch ((ruleLists.last, directive)) {
        (true, null) => _DeclarationContext.style,
        (true, 'font-face' || 'counter-style') =>
          _DeclarationContext.descriptor,
        _ => _DeclarationContext.none,
      });
      ruleLists.add(group);
      starts.add(index + 1);
      badStrings.add(false);
    } else if (parentheses == 0 && brackets == 0 && char == '}') {
      normalizeDeclaration(starts.last, index);
      if (badStrings.last && discardedStart == null) {
        output.write(source.substring(copied, starts.last));
        copied = index;
      }
      if (discardedStart != null && ruleLists.length == discardedDepth) {
        output.write(source.substring(copied, discardedStart));
        copied = index + 1;
        discardedStart = null;
      }
      if (ruleLists.length > 1) {
        ruleLists.removeLast();
        starts.removeLast();
        badStrings.removeLast();
        declarationContexts.removeLast();
      }
      starts[starts.length - 1] = index + 1;
      badStrings[badStrings.length - 1] = false;
    } else if (parentheses == 0 && brackets == 0 && char == ';') {
      final start = starts.last;
      final directive = _directiveName(source, start, index);
      // 限定规则头中的分号不结束其前导，不能把损坏字符串后的选择器另行激活。
      if (badStrings.last && ruleLists.last && directive == null) continue;
      if (discardedStart == null &&
          (badStrings.last ||
              directive != null &&
                  (!_statementRules.contains(directive) ||
                      hasRaw && _hasRawNonPrintable(source, start, index)))) {
        output.write(source.substring(copied, start));
        copied = index + 1;
      } else {
        normalizeDeclaration(start, index);
      }
      starts[starts.length - 1] = index + 1;
      badStrings[badStrings.length - 1] = false;
    }
  }
  if (parentheses == 0 && brackets == 0) {
    normalizeDeclaration(starts.last, source.length);
  }
  if (discardedStart != null || badStrings.last) {
    output.write(source.substring(copied, discardedStart ?? starts.last));
    return output.toString();
  }
  if (copied == 0) return source;
  output.write(source.substring(copied));
  return output.toString();
}

/// 规则列表中的计数规则头按位置适配；声明层字重在 csslib 强转前按受控九档规范化。
/// 字符串、注释与普通选择器不参与声明改写。
/// 规则身份由改写位置确定，不会把作者恰好同名的普通选择器误认成计数规则。
css.StyleSheet parseFlowCssStyleSheet(String source) {
  source = normalizeFlowCssNulls(source);
  source = _recoverFlowCssRules(source);
  source = normalizeFlowCssImageFunctions(source);
  final output = StringBuffer();
  final names = <int, String>{};
  final identifiers = <int, String>{};
  final numericTokens = <int, FlowCssProtectedNumericToken>{};
  final fontDeclarations = <int>{};
  final conditions = <int, ({String kind, String text})>{};
  final selectorFragments = <int, String>{};
  var copied = 0;
  var depth = 0;
  final statementStarts = <int, int>{0: 0};
  final ruleLists = <int>{0};
  final counterBlocks = <int>{};
  final valueBlocks = <int>{};
  var parentheses = 0;
  var nextCounter = false;
  var nextConditional = false;
  var repairing = false;
  var directiveHead = false;
  for (var i = 0; i < source.length; i++) {
    final char = source[i];
    if (char == '/' && i + 1 < source.length && source[i + 1] == '*') {
      final end = source.indexOf('*/', i + 2);
      if (end < 0) break;
      i = end + 1;
    } else if (char == '"' || char == "'") {
      final quote = char;
      for (i++; i < source.length; i++) {
        if (source[i] == r'\') {
          // csslib 会把反斜线后的同类引号误判成结尾，改写为等价 CSS 十六进制转义。
          if (i + 1 < source.length && source[i + 1] == quote) {
            output.write(source.substring(copied, i));
            output.write('\\${quote.codeUnitAt(0).toRadixString(16)} ');
            copied = i + 2;
          }
          i++;
        } else if (source[i] == quote) {
          break;
        }
      }
    } else if ((parentheses == 0 && valueBlocks.contains(depth)
            ? consumeFlowCssProtectedNumericToken(source, i)
            : null)
        case final token?) {
      output.write(source.substring(copied, i));
      output.write(' '); // 数值 token 可紧邻前一数值；占位不能将它们重新粘合。
      numericTokens[output.length] = token;
      output.write(token.placeholder);
      copied = token.end;
      i = token.end - 1;
    } else if (_valueIdentifier(source, i, repairing && parentheses == 0)
        case final token?) {
      final raw = source.substring(i, token.end);
      if (raw.contains(r'\') &&
          (token.end >= source.length || source[token.end] != '(')) {
        output.write(source.substring(copied, i));
        identifiers[output.length] = token.value;
        output.write('fbooks-css-identifier-${identifiers.length}');
        copied = token.end;
      }
      i = token.end - 1;
    } else if (_valueIdentifier(
          source,
          i,
          ruleLists.contains(depth) && !directiveHead,
        )
        case final token?) {
      final protected = protectFlowCssTypeSelector(
        source,
        i,
        copied,
        output,
        selectorFragments,
      )!;
      copied = protected.copied;
      i = token.end - 1;
    } else if (char == r'\') {
      i++;
    } else if (char == '(') {
      parentheses++;
    } else if (char == ')') {
      if (parentheses > 0) parentheses--;
    } else if (char == '{' && parentheses == 0) {
      final head = source.substring(statementStarts[depth] ?? 0, i);
      final group =
          ruleLists.contains(depth) &&
          (nextConditional ||
              RegExp(
                r'^\s*@(?:media|supports)\b',
                caseSensitive: false,
              ).hasMatch(head.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), ' ')));
      depth++;
      statementStarts[depth] = i + 1;
      valueBlocks.remove(depth);
      if (group) ruleLists.add(depth);
      if (nextCounter) counterBlocks.add(depth);
      nextCounter = false;
      nextConditional = false;
      repairing = false;
      directiveHead = false;
    } else if (char == '}' && parentheses == 0) {
      statementStarts.remove(depth);
      valueBlocks.remove(depth);
      ruleLists.remove(depth);
      counterBlocks.remove(depth);
      if (depth > 0) depth--;
      statementStarts[depth] = i + 1;
      valueBlocks.remove(depth);
      repairing = false;
      directiveHead = false;
    } else if (char == ';' && parentheses == 0) {
      statementStarts[depth] = i + 1;
      valueBlocks.remove(depth);
      repairing = false;
      directiveHead = false;
    } else if ((char == '.' || char == '#') &&
        ruleLists.contains(depth) &&
        !directiveHead) {
      final protected = protectFlowCssIdentifierSelector(
        source,
        i,
        copied,
        output,
        selectorFragments,
      );
      if (protected != null) {
        copied = protected.copied;
        i = protected.end - 1;
      }
    } else if (char == '[' && ruleLists.contains(depth) && !directiveHead) {
      final protected = protectFlowCssAttribute(
        source,
        i,
        copied,
        output,
        selectorFragments,
      );
      if (protected == null) {
        continue;
      }
      copied = protected.copied;
      i = protected.end - 1;
    } else if (char == ':' && ruleLists.contains(depth) && !directiveHead) {
      final protected =
          protectFlowCssNth(source, i, copied, output, selectorFragments) ??
          protectFlowCssNegation(
            source,
            i,
            copied,
            output,
            selectorFragments,
          ) ??
          protectFlowCssChoice(source, i, copied, output, selectorFragments);
      if (protected == null) {
        continue;
      }
      copied = protected.copied;
      i = protected.end - 1;
    } else if (char == ':' &&
        depth > 0 &&
        !ruleLists.contains(depth) &&
        parentheses == 0) {
      if (!valueBlocks.add(depth)) continue;
      final start = statementStarts[depth] ?? i;
      final property = parseFlowCssIdentifier(source.substring(start, i))
          ?.toLowerCase();
      final valueEnd = _declarationValueEnd(source, i + 1);
      if (valueEnd != null &&
          property != null &&
          isFlowCssSimpleLengthProperty(property)) {
        // 不能让依赖的部分恢复把坏数字变成合法零，或吞掉后续规则。
        if (inspectFlowCssSimpleLengthValue(source.substring(i + 1, valueEnd))
                ?.valid ==
            false) {
          output.write(source.substring(copied, start));
          copied = valueEnd;
          i = valueEnd - 1;
          continue;
        }
      }
      // 属性名或值中的原始非打印 token 不能让依赖提前结束并丢失后续规则。
      if (valueEnd != null &&
          (_hasRawNonPrintable(source, start, i) ||
              _hasRawNonPrintable(source, i + 1, valueEnd))) {
        output.write(source.substring(copied, start));
        copied = valueEnd;
        i = valueEnd - 1;
        continue;
      }
      // DartStyle 的 font 简写对非 px 绝对行高触发断言；仅借用普通声明 AST。
      if (property == 'font' && valueEnd != null) {
        final propertyStart = skipFlowCssSpace(source, start);
        output.write(source.substring(copied, propertyStart));
        fontDeclarations.add(output.length);
        output.write('fbooks-font:');
        copied = i + 1;
      }
      if ((property == 'font-weight' || property == 'direction') &&
          valueEnd != null) {
        final priority = splitFlowCssDeclarationPriority(
          source.substring(i + 1, valueEnd),
        );
        // 方向仅在完整标识符边界规范化；函数与 URL 仍走普通 AST，保留资源契约。
        if (property == 'font-weight' ||
            parseFlowCssIdentifier(priority.value) != null) {
          final value = property == 'font-weight'
              ? parseFlowCssFontWeight(priority.value)
              : parseFlowCssDirection(priority.value);
          output.write(source.substring(copied, start));
          if (value != null) {
            output.write(
              '$property:$value${priority.important ? '!important' : ''}',
            );
          }
          copied = valueEnd;
          i = valueEnd - 1;
          continue;
        }
      }
      repairing =
          property == 'font' ||
          property == 'font-family' ||
          property == 'text-decoration' ||
          property == 'text-decoration-line' ||
          property == 'display' ||
          property == 'text-align' ||
          property == 'border-spacing' ||
          property == 'empty-cells' ||
          property == 'border-collapse' ||
          property == 'font-style' ||
          property == 'height' ||
          property == 'width' ||
          property == 'list-style' ||
          property == 'list-style-type' ||
          counterBlocks.contains(depth) &&
              _counterDescriptors.contains(property);
    } else if (char == '@' && ruleLists.contains(depth) && parentheses == 0) {
      directiveHead = true;
      final keyword = consumeFlowCssIdentifier(source, i + 1);
      if (const {'supports', 'media'}.contains(keyword?.value.toLowerCase())) {
        final end = _conditionalHeaderEnd(source, keyword!.end);
        output.write(source.substring(copied, i));
        if (end.block) {
          // MediaDirective 的 span 从 media 标识符开始，不包含前面的 @。
          conditions[output.length + 1] = (
            kind: keyword.value.toLowerCase(),
            text: source.substring(keyword.end, end.end).trim(),
          );
          output.write('@media all ');
          nextConditional = true;
          copied = end.end;
          i = end.end - 1;
        } else {
          // 无块或未闭合条件消费到分号／EOF；后续独立规则仍可正常解析。
          output.write('@media not all {}');
          copied = end.end < source.length ? end.end + 1 : source.length;
          statementStarts[depth] = copied;
          valueBlocks.remove(depth);
          repairing = false;
          nextCounter = nextConditional = false;
          directiveHead = false;
          i = copied - 1;
        }
        continue;
      }
      if (keyword?.value.toLowerCase() != 'counter-style') continue;
      final name = consumeFlowCssIdentifier(
        source,
        skipFlowCssSpace(source, keyword!.end),
      );
      if (name == null) continue;
      final end = skipFlowCssSpace(source, name.end);
      if (end >= source.length || source[end] != '{') continue;
      output.write(source.substring(copied, i));
      names[output.length] = name.value;
      output.write('fbooks-counter-style-${names.length} ');
      nextCounter = true;
      i = end - 1;
      copied = i + 1;
    }
  }
  output.write(source.substring(copied));
  css.StyleSheet sheet;
  try {
    sheet = css.parse(output.toString());
  } catch (_) {
    // 可选样式（如依赖解析器不支持的超大整数）不能阻塞可读正文。
    return css.StyleSheet([], null);
  }
  void restoreRules(List<css.TreeNode> rules) {
    for (var i = 0; i < rules.length; i++) {
      final rule = rules[i];
      final name = names[rule.span?.start.offset];
      if (rule is css.ImportDirective) {
        rules[i] = FlowCssImportDirective(rule);
      } else if (name != null && rule is css.RuleSet) {
        rules[i] = FlowCssCounterStyleRule(name, rule);
      } else if (rule is css.MediaDirective) {
        restoreRules(rule.rules);
        if (conditions[rule.span.start.offset] case final condition?) {
          rules[i] = condition.kind == 'supports'
              ? FlowCssSupportsRule(condition.text, rule)
              : FlowCssMediaRule(condition.text, rule);
        }
      } else if (rule is css.SupportsDirective) {
        restoreRules(rule.groupRuleBody);
      }
    }
  }

  restoreRules(sheet.topLevels);
  sheet.visit(FlowCssSelectorSourceRestorer(selectorFragments));
  sheet.visit(_RestoreIdentifiers(identifiers, fontDeclarations));
  sheet.visit(FlowCssImageTermNormalizer());
  sheet.visit(FlowCssNumericTermNormalizer(tokens: numericTokens));
  return sheet;
}
