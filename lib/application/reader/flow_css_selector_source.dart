import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';
import 'package:fbooks/application/reader/flow_css_attribute_value.dart';

const flowCssNthNames = {
  'nth-child',
  'nth-last-child',
  'nth-of-type',
  'nth-last-of-type',
};

/// 完整配平后才识别函数；损坏字符串和跨声明边界不修复。
({String name, int start, int end})? flowCssFunctionArgument(
  String source,
  int colon, {
  required Set<String> names,
}) {
  if (colon < 0 || colon >= source.length || source[colon] != ':') {
    return null;
  }
  final nameStart = skipFlowCssComments(source, colon + 1);
  final name = nameStart == null
      ? null
      : consumeFlowCssIdentifier(source, nameStart);
  if (name == null ||
      !names.contains(flowCssAsciiLowercase(name.value)) ||
      name.end >= source.length ||
      source[name.end] != '(') {
    return null;
  }
  final start = name.end + 1;
  final stack = <String>['('];
  const pairs = {')': '(', ']': '['};
  for (var i = start; i < source.length; i++) {
    if (i - colon >= 65536) {
      return null;
    }
    final char = source[i];
    if (source.startsWith('/*', i)) {
      final end = source.indexOf('*/', i + 2);
      if (end < 0) return null;
      i = end + 1;
    } else if (char == '"' || char == "'") {
      final end = consumeFlowCssStringEnd(
        source,
        i,
        limit: 65536 - (i - colon),
      );
      if (end == null) {
        return null;
      }
      i = end - 1;
    } else if (char == r'\') {
      i++;
    } else if (char == '(' || char == '[') {
      stack.add(char);
    } else if (pairs.containsKey(char)) {
      if (stack.isEmpty || stack.removeLast() != pairs[char]) return null;
      if (stack.isEmpty) {
        return (name: flowCssAsciiLowercase(name.value), start: start, end: i);
      }
    } else if (const {'{', '}', ';'}.contains(char)) {
      return null;
    }
  }
  return null;
}

({String name, int start, int end})? flowCssNthArgument(
  String source,
  int colon,
) => flowCssFunctionArgument(source, colon, names: flowCssNthNames);

/// 已识别函数整体等长保护；名字与参数恢复到同一父选择器源码。
({int end, int copied})? protectFlowCssNth(
  String source,
  int colon,
  int copied,
  StringBuffer output,
  Map<int, String> fragments,
) {
  final argument = flowCssNthArgument(source, colon);
  if (argument == null || argument.start == argument.end) {
    return null;
  }
  output.write(source.substring(copied, colon));
  final raw = source.substring(colon, argument.end + 1);
  fragments[output.length] = raw;
  final head = ':${argument.name}(1';
  output.write('$head${' ' * (raw.length - head.length - 1)})');
  return (end: argument.end + 1, copied: argument.end + 1);
}

/// 原生 not 只承载外层身份；真实参数由恢复源码独立解析为受控 AST。
({int end, int copied})? protectFlowCssNegation(
  String source,
  int colon,
  int copied,
  StringBuffer output,
  Map<int, String> fragments,
) {
  final argument = flowCssFunctionArgument(source, colon, names: const {'not'});
  if (argument == null || argument.start == argument.end) {
    return null;
  }
  output.write(source.substring(copied, colon));
  final raw = source.substring(colon, argument.end + 1);
  fragments[output.length] = raw;
  output.write(':not(*${' ' * (raw.length - 7)})');
  return (end: argument.end + 1, copied: argument.end + 1);
}

/// 正向逻辑函数只借用等长函数占位，实际名字和完整参数从源码恢复。
({int end, int copied})? protectFlowCssChoice(
  String source,
  int colon,
  int copied,
  StringBuffer output,
  Map<int, String> fragments,
) {
  final argument = flowCssFunctionArgument(
    source,
    colon,
    names: const {'is', 'where'},
  );
  if (argument == null) return null;
  final raw = source.substring(colon, argument.end + 1);
  output.write(source.substring(copied, colon));
  fragments[output.length] = raw;
  output.write(':x(0${' ' * (raw.length - 5)})');
  return (end: argument.end + 1, copied: argument.end + 1);
}

class _SourceSelector extends css.Selector {
  _SourceSelector(css.Selector selector, this.sourceText)
    : super(selector.simpleSelectorSequences, selector.span);
  final String sourceText;
  @override
  _SourceSelector clone() => _SourceSelector(super.clone(), sourceText);
}

String? flowCssSelectorSource(css.Selector selector) =>
    selector is _SourceSelector ? selector.sourceText : selector.span?.text;

/// 按完整 token 前进，避免对无转义的长名字重复扫描每个后缀。
({int end, int copied})? protectFlowCssTypeSelector(
  String source,
  int start,
  int copied,
  StringBuffer output,
  Map<int, String> fragments,
) {
  final token = consumeFlowCssIdentifier(source, start);
  if (token == null) {
    return null;
  }
  final raw = source.substring(start, token.end);
  if (!raw.contains(r'\')) {
    return (end: token.end, copied: copied);
  }
  output.write(source.substring(copied, start));
  fragments[output.length] = raw;
  output.write('x' * raw.length);
  return (end: token.end, copied: token.end);
}

/// 类标点后注释与转义类名／ID 保留原生身份及完整 UTF-16 宽度。
({int end, int copied})? protectFlowCssIdentifierSelector(
  String source,
  int start,
  int copied,
  StringBuffer output,
  Map<int, String> fragments,
) {
  final nameStart = source[start] == '.'
      ? skipFlowCssComments(source, start + 1)
      : start + 1;
  final token = nameStart == null
      ? null
      : consumeFlowCssIdentifier(source, nameStart);
  if (token == null) {
    return null;
  }
  final raw = source.substring(start, token.end);
  if (!raw.contains(r'\') && !raw.contains('/*')) {
    return null;
  }
  output.write(source.substring(copied, start));
  fragments[output.length] = raw;
  output.write('${source[start]}${'x' * (raw.length - 1)}');
  return (end: token.end, copied: token.end);
}

/// 属性值和标志等长保护，原文只保存在显式源码片段中。
({int end, int copied})? protectFlowCssAttribute(
  String source,
  int start,
  int copied,
  StringBuffer output,
  Map<int, String> fragments,
) {
  final token = parseFlowCssAttributeValue(source, start);
  if (token == null || !token.requiresProtection && token.flag == null) {
    return null;
  }
  output.write(source.substring(copied, start));
  final raw = source.substring(start, token.end);
  fragments[output.length] = raw;
  output.write('[x${' ' * (raw.length - 3)}]');
  return (end: token.end, copied: token.end);
}

/// 恢复成员源码并保留原始分隔间隙，不能用 AST 成员重建后丢掉坏逗号或遗漏成员。
String? flowCssSelectorGroupSource(css.SelectorGroup group) {
  final span = group.span;
  if (span == null) {
    return null;
  }
  final source = span.text;
  final output = StringBuffer();
  var copied = 0;
  for (final selector in group.selectors) {
    final part = selector.span;
    if (part == null) {
      return source;
    }
    final start = part.start.offset - span.start.offset;
    final end = part.end.offset - span.start.offset;
    if (start < copied || end < start || end > source.length) {
      return source;
    }
    output.write(source.substring(copied, start));
    output.write(
      flowCssSelectorSource(selector) ?? source.substring(start, end),
    );
    copied = end;
  }
  output.write(source.substring(copied));
  return output.toString();
}

/// 等长保护后恢复完整选择器源码，不以临时 AST 值判断语义。
class FlowCssSelectorSourceRestorer extends css.Visitor {
  FlowCssSelectorSourceRestorer(Map<int, String> fragments)
    : _fragments = fragments.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));
  final List<MapEntry<int, String>> _fragments;
  @override
  void visitSelectorGroup(css.SelectorGroup node) {
    for (var i = 0; i < node.selectors.length; i++) {
      final selector = node.selectors[i];
      final span = selector.span;
      if (span == null) continue;
      var low = 0, high = _fragments.length;
      while (low < high) {
        final middle = (low + high) ~/ 2;
        if (_fragments[middle].key < span.start.offset) {
          low = middle + 1;
        } else {
          high = middle;
        }
      }
      final entries = <MapEntry<int, String>>[];
      for (
        var index = low;
        index < _fragments.length && _fragments[index].key < span.end.offset;
        index++
      ) {
        final entry = _fragments[index];
        if (entry.key + entry.value.length <= span.end.offset) {
          entries.add(entry);
        }
      }
      if (entries.isEmpty) {
        // FileSpan.text 会重新构造片段；名字校验复用不可变源码。
        node.selectors[i] = _SourceSelector(selector, span.text);
        continue;
      }
      final output = StringBuffer();
      final source = span.text;
      var copied = 0;
      for (final entry in entries) {
        final start = entry.key - span.start.offset;
        output.write(source.substring(copied, start));
        output.write(entry.value);
        copied = start + entry.value.length;
      }
      output.write(source.substring(copied));
      node.selectors[i] = _SourceSelector(selector, output.toString());
    }
    super.visitSelectorGroup(node);
  }
}

css.SelectorGroup? parseFlowCssSelectorGroup(
  String source, {
  required List<css.Message> errors,
}) {
  source = normalizeFlowCssNulls(source);
  final output = StringBuffer();
  final fragments = <int, String>{};
  var copied = 0;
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
    } else if (char == '.' || char == '#') {
      final protected = protectFlowCssIdentifierSelector(
        source,
        i,
        copied,
        output,
        fragments,
      );
      if (protected != null) {
        copied = protected.copied;
        i = protected.end - 1;
      }
    } else if (char == '[') {
      final protected = protectFlowCssAttribute(
        source,
        i,
        copied,
        output,
        fragments,
      );
      if (protected == null) {
        continue;
      }
      copied = protected.copied;
      i = protected.end - 1;
    } else if (char == ':') {
      final protected =
          protectFlowCssNth(source, i, copied, output, fragments) ??
          protectFlowCssNegation(source, i, copied, output, fragments) ??
          protectFlowCssChoice(source, i, copied, output, fragments);
      if (protected == null) {
        continue;
      }
      copied = protected.copied;
      i = protected.end - 1;
    } else {
      final protected = protectFlowCssTypeSelector(
        source,
        i,
        copied,
        output,
        fragments,
      );
      if (protected != null) {
        copied = protected.copied;
        i = protected.end - 1;
      } else if (char == r'\') {
        i++;
      }
    }
  }
  output.write(source.substring(copied));
  final group = css.parseSelectorGroup(output.toString(), errors: errors);
  if (group != null) group.visit(FlowCssSelectorSourceRestorer(fragments));
  return group;
}
