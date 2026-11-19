import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;

/// csslib 尚未识别 @counter-style；借用其声明解析，保留独立的规则身份。
class FlowCssCounterStyleRule extends css.RuleSet {
  FlowCssCounterStyleRule(this.name, css.RuleSet rule)
    : super(rule.selectorGroup, rule.declarationGroup, rule.span);

  final String name;

  @override
  FlowCssCounterStyleRule clone() =>
      FlowCssCounterStyleRule(name, super.clone());
}

final _header = RegExp(
  r'@counter-style\s+((?:--|[-]?[_a-zA-Z\u0080-\uFFFF])[-_a-zA-Z0-9\u0080-\uFFFF]*)\s*(?=\{)',
  caseSensitive: false,
);

/// 仅替换顶层规则头；字符串、注释、转义及嵌套规则内的相同文字保持原样。
/// 规则身份由改写位置确定，不会把作者恰好同名的普通选择器误认成计数规则。
css.StyleSheet parseFlowCssStyleSheet(String source) {
  final output = StringBuffer();
  final names = <int, String>{};
  var copied = 0;
  var depth = 0;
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
    } else if (char == r'\') {
      i++;
    } else if (char == '{') {
      depth++;
    } else if (char == '}') {
      if (depth > 0) depth--;
    } else if (char == '@' && depth == 0) {
      final match = _header.matchAsPrefix(source, i);
      if (match == null) continue;
      output.write(source.substring(copied, i));
      names[output.length] = match[1]!;
      output.write('fbooks-counter-style-${names.length} ');
      i = match.end - 1;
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
  return sheet;
}
