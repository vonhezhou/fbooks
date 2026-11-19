import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';

const flowCssNthNames = {
  'nth-child',
  'nth-last-child',
  'nth-of-type',
  'nth-last-of-type',
};

/// 完整配平后才保护参数；函数名转义、损坏字符串和跨声明边界不修复。
({int start, int end})? flowCssNthArgument(String source, int colon) {
  final name = consumeFlowCssIdentifier(source, colon + 1);
  if (name == null ||
      !flowCssNthNames.contains(name.value.toLowerCase()) ||
      source.substring(colon + 1, name.end).contains(r'\') ||
      name.end >= source.length ||
      source[name.end] != '(') {
    return null;
  }
  final start = name.end + 1;
  final stack = <String>['('];
  const pairs = {')': '(', ']': '['};
  for (var i = start; i < source.length; i++) {
    final char = source[i];
    if (source.startsWith('/*', i)) {
      final end = source.indexOf('*/', i + 2);
      if (end < 0) return null;
      i = end + 1;
    } else if (char == '"' || char == "'") {
      final quote = char;
      var closed = false;
      for (i++; i < source.length; i++) {
        if (source[i] == r'\') {
          i++;
        } else if (source[i] == quote) {
          closed = true;
          break;
        } else if (const {'\n', '\r', '\f'}.contains(source[i])) {
          return null;
        }
      }
      if (!closed) return null;
    } else if (char == r'\') {
      i++;
    } else if (char == '(' || char == '[') {
      stack.add(char);
    } else if (pairs.containsKey(char)) {
      if (stack.isEmpty || stack.removeLast() != pairs[char]) return null;
      if (stack.isEmpty) return (start: start, end: i);
    } else if (const {'{', '}', ';'}.contains(char)) {
      return null;
    }
  }
  return null;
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

/// 所有改写等长；只替换父选择器源码契约，函数 argument AST 不用于语义判断。
class FlowCssNthSourceRestorer extends css.Visitor {
  FlowCssNthSourceRestorer(Map<int, String> arguments)
    : _arguments = arguments.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));
  final List<MapEntry<int, String>> _arguments;
  @override
  void visitSelectorGroup(css.SelectorGroup node) {
    for (var i = 0; i < node.selectors.length; i++) {
      final selector = node.selectors[i];
      final span = selector.span;
      if (span == null) continue;
      var low = 0, high = _arguments.length;
      while (low < high) {
        final middle = (low + high) ~/ 2;
        if (_arguments[middle].key < span.start.offset) {
          low = middle + 1;
        } else {
          high = middle;
        }
      }
      final entries = <MapEntry<int, String>>[];
      for (
        var index = low;
        index < _arguments.length && _arguments[index].key < span.end.offset;
        index++
      ) {
        final entry = _arguments[index];
        if (entry.key + entry.value.length <= span.end.offset) {
          entries.add(entry);
        }
      }
      if (entries.isEmpty) continue;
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
  final output = StringBuffer();
  final arguments = <int, String>{};
  var copied = 0, parentheses = 0;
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
    } else if (char == ':' && parentheses == 0) {
      final argument = flowCssNthArgument(source, i);
      if (argument == null || argument.start == argument.end) continue;
      output.write(source.substring(copied, argument.start));
      final raw = source.substring(argument.start, argument.end);
      arguments[output.length] = raw;
      output.write('1${' ' * (raw.length - 1)})');
      copied = argument.end + 1;
      i = argument.end;
    } else if (char == '(') {
      parentheses++;
    } else if (char == ')' && parentheses > 0) {
      parentheses--;
    }
  }
  output.write(source.substring(copied));
  final group = css.parseSelectorGroup(output.toString(), errors: errors);
  if (group != null) group.visit(FlowCssNthSourceRestorer(arguments));
  return group;
}
