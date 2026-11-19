import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';

/// csslib 尚未识别 @counter-style；借用其声明解析，保留独立的规则身份。
class FlowCssCounterStyleRule extends css.RuleSet {
  FlowCssCounterStyleRule(this.name, css.RuleSet rule)
    : super(rule.selectorGroup, rule.declarationGroup, rule.span);

  final String name;

  @override
  FlowCssCounterStyleRule clone() =>
      FlowCssCounterStyleRule(name, super.clone());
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
  _RestoreIdentifiers(this.names);
  final Map<int, String> names;
  @override
  void visitLiteralTerm(css.LiteralTerm node) {
    final name = names[node.span?.start.offset];
    if (name == null) return;
    node.text = serializeFlowCssIdentifier(name);
    node.value = node.text;
  }
}

/// 仅替换顶层规则头；字符串、注释、转义及嵌套规则内的相同文字保持原样。
/// 规则身份由改写位置确定，不会把作者恰好同名的普通选择器误认成计数规则。
css.StyleSheet parseFlowCssStyleSheet(String source) {
  final output = StringBuffer();
  final names = <int, String>{};
  final identifiers = <int, String>{};
  var copied = 0;
  var depth = 0;
  var parentheses = 0;
  var counterBlock = false;
  var nextCounter = false;
  var declarationStart = 0;
  var repairing = false;
  var inValue = false;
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
    } else if (_valueIdentifier(
          source,
          i,
          repairing && depth == 1 && parentheses == 0,
        )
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
    } else if (char == r'\') {
      i++;
    } else if (char == '(') {
      parentheses++;
    } else if (char == ')') {
      if (parentheses > 0) parentheses--;
    } else if (char == '{' && parentheses == 0) {
      depth++;
      if (depth == 1) {
        counterBlock = nextCounter;
        nextCounter = false;
        declarationStart = i + 1;
        repairing = false;
        inValue = false;
      }
    } else if (char == '}' && parentheses == 0) {
      if (depth > 0) depth--;
      repairing = false;
      inValue = false;
    } else if (char == ';' && depth == 1 && parentheses == 0) {
      declarationStart = i + 1;
      repairing = false;
      inValue = false;
    } else if (char == ':' && depth == 1 && parentheses == 0 && !inValue) {
      inValue = true;
      final property = source
          .substring(declarationStart, i)
          .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
          .trim()
          .toLowerCase();
      repairing =
          property == 'list-style' ||
          property == 'list-style-type' ||
          counterBlock && _counterDescriptors.contains(property);
    } else if (char == '@' && depth == 0 && parentheses == 0) {
      final keyword = consumeFlowCssIdentifier(source, i + 1);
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
  for (var i = 0; i < sheet.topLevels.length; i++) {
    final rule = sheet.topLevels[i];
    final name = names[rule.span?.start.offset];
    if (name != null && rule is css.RuleSet) {
      sheet.topLevels[i] = FlowCssCounterStyleRule(name, rule);
    }
  }
  sheet.visit(_RestoreIdentifiers(identifiers));
  return sheet;
}
