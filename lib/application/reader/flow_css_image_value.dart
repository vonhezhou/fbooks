import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';
import 'package:csslib/visitor.dart' as css;

final flowCssImageUrlPattern = RegExp(
  r'''url\(\s*(?:"([^"]*)"|'([^']*)'|([^)]*))\s*\)''',
  caseSensitive: false,
);

String decodeFlowCssImageUrlBody(String source) {
  final value = source.trim();
  final quoted =
      value.length >= 2 &&
      (value.startsWith('"') && value.endsWith('"') ||
          value.startsWith("'") && value.endsWith("'"));
  return decodeFlowCssStringContent(
    quoted ? value.substring(1, value.length - 1) : value,
  );
}

/// 带类型的已解码 URI，打印／克隆时不能再次去引号或解码反斜杠。
class FlowCssImageUriTerm extends css.UriTerm {
  FlowCssImageUriTerm(css.UriTerm term, {bool decoded = false})
    : super(
        decoded ? term.text : decodeFlowCssImageUrlBody(term.text),
        term.span,
      );

  @override
  FlowCssImageUriTerm clone() => FlowCssImageUriTerm(this, decoded: true);
}

class FlowCssImportDirective extends css.ImportDirective {
  FlowCssImportDirective(css.ImportDirective rule, {bool decoded = false})
    : super(
        decoded
            ? rule.import
            : decodeFlowCssImportReference(rule.import, rule.span.text),
        rule.mediaQueries,
        rule.span,
      );

  @override
  FlowCssImportDirective clone() =>
      FlowCssImportDirective(super.clone(), decoded: true);
}

class FlowCssImageTermNormalizer extends css.Visitor {
  @override
  void visitExpressions(css.Expressions node) {
    for (var index = 0; index < node.expressions.length; index++) {
      final term = node.expressions[index];
      if (term is css.UriTerm && term is! FlowCssImageUriTerm) {
        node.expressions[index] = FlowCssImageUriTerm(term);
      }
    }
    super.visitExpressions(node);
  }
}

String decodeFlowCssImportReference(String value, String source) {
  var index = skipFlowCssSpace(source, 0);
  if (index < source.length && source[index] == '@') index++;
  final keyword = consumeFlowCssIdentifier(source, index);
  if (keyword?.value.toLowerCase() == 'import') {
    index = skipFlowCssSpace(source, keyword!.end);
    final function = consumeFlowCssIdentifier(source, index);
    if (function?.value.toLowerCase() == 'url' &&
        function!.end < source.length &&
        source[function.end] == '(') {
      return decodeFlowCssImageUrlBody(value);
    }
  }
  return decodeFlowCssStringContent(value);
}

/// csslib 仅对小写 url 启用 URI token 解析；先规范函数名，保留内容身份。
String normalizeFlowCssImageFunctions(String source) {
  final output = StringBuffer();
  var copied = 0;
  for (var index = 0; index < source.length; index++) {
    final char = source[index];
    if (source.startsWith('/*', index)) {
      final end = source.indexOf('*/', index + 2);
      if (end < 0) break;
      index = end + 1;
    } else if (char == '"' || char == "'") {
      final end = consumeFlowCssStringEnd(source, index, limit: source.length);
      if (end != null) {
        index = end - 1;
        continue;
      }
      final quote = char;
      for (index++; index < source.length; index++) {
        if (source[index] == r'\') {
          index++;
        } else if (source[index] == quote ||
            const {'\n', '\r', '\f'}.contains(source[index])) {
          break;
        }
      }
    } else if (consumeFlowCssIdentifier(source, index) case final token?) {
      if (isFlowCssFunctionIdentifier(source, index, token.end) &&
          token.value.toLowerCase() == 'url' &&
          source.substring(index, token.end) != 'url') {
        output.write(source.substring(copied, index));
        output.write('url');
        copied = token.end;
      }
      index = token.end - 1;
    }
  }
  output.write(source.substring(copied));
  return output.toString();
}

/// 受控单 URL 声明的引用；空引用仍是语法值，资源策略由调用方处理。
String? parseFlowCssImageReference(String source) {
  final value = source.trim();
  final match = flowCssImageUrlPattern.firstMatch(value);
  if (match == null || match.start != 0 || match.end != value.length) {
    return null;
  }
  return decodeFlowCssStringContent((match[1] ?? match[2] ?? match[3]!).trim());
}
