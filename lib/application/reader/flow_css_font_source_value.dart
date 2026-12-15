import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_font_family_value.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_printer.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';

const _formats = {
  'collection',
  'embedded-opentype',
  'opentype',
  'svg',
  'truetype',
  'woff',
  'woff2',
};
const _technologies = {
  'features-opentype',
  'features-aat',
  'features-graphite',
  'variations',
  'palettes',
  'incremental',
  'color-colrv0',
  'color-colrv1',
  'color-svg',
  'color-sbix',
  'color-cbdt',
};

typedef FlowCssFontSource = ({
  String reference,
  String? format,
  bool incremental,
});

({String name, String body})? _function(css.Expression term) {
  if (term is! css.FunctionTerm) return null;
  final name = parseFlowCssIdentifier(term.text);
  if (name == null) return null;
  final printer = FlowCssPrinter();
  term.visit(printer);
  final text = printer.toString();
  final opening = text.indexOf('(');
  if (opening < 0 || !text.endsWith(')')) return null;
  return (
    name: flowCssAsciiLowercase(name),
    body: text.substring(opening + 1, text.length - 1),
  );
}

String? _format(String source) {
  final start = skipFlowCssSpace(source, 0);
  final end = consumeFlowCssStringEnd(source, start, limit: source.length);
  if (end != null) {
    return skipFlowCssSpace(source, end) == source.length
        ? flowCssAsciiLowercase(
            decodeFlowCssStringContent(source.substring(start + 1, end - 1)),
          )
        : null;
  }
  final name = parseFlowCssIdentifier(source);
  final normalized = name == null ? null : flowCssAsciiLowercase(name);
  return _formats.contains(normalized) ? normalized : null;
}

/// src 按顶层列表验证完整项；null 为无有效项，空列表为仅 local 的有效覆盖。
/// 本层保留格式身份，加载器决定可用性；不遍历未知函数的 URL。
List<FlowCssFontSource>? parseFlowCssFontSources(css.Expression? expression) {
  if (expression is! css.Expressions) return null;
  final groups = <List<css.Expression>>[[]];
  for (final term in expression.expressions) {
    if (term is css.OperatorComma) {
      groups.add([]);
    } else {
      groups.last.add(term);
    }
  }
  var valid = false;
  final urls = <FlowCssFontSource>[];
  source:
  for (final group in groups) {
    if (group.isEmpty) continue;
    final first = group.first;
    if (first is! css.UriTerm) {
      final function = _function(first);
      if (group.length == 1 &&
          function?.name == 'local' &&
          parseFlowCssNamedFontFamily(function!.body) != null) {
        valid = true;
      }
      continue;
    }
    var index = 1;
    String? formatName;
    var incremental = false;
    if (index < group.length) {
      final format = _function(group[index]);
      if (format?.name == 'format') {
        formatName = _format(format!.body);
        if (formatName == null) continue;
        index++;
      }
    }
    if (index < group.length) {
      final tech = _function(group[index]);
      if (tech?.name == 'tech') {
        for (final part in tech!.body.split(',')) {
          final name = parseFlowCssIdentifier(part);
          if (name == null) continue source;
          final key = flowCssAsciiLowercase(name);
          if (!_technologies.contains(key)) continue source;
          if (key == 'incremental') incremental = true;
        }
        index++;
      }
    }
    if (index != group.length) continue;
    valid = true;
    // URI 已由共享规范化器单次解码，不能再次去引号或反转义。
    urls.add((
      reference: first.text,
      format: formatName,
      incremental: incremental,
    ));
  }
  return valid ? List.unmodifiable(urls) : null;
}
