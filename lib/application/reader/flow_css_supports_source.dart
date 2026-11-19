import 'package:fbooks/application/reader/flow_css_identifier.dart';

class _InvalidSupportsSource implements Exception {
  const _InvalidSupportsSource();
}

/// 受控前向兼容条件为 false；声明有效性仍由既有严格解析入口提供。
bool? evaluateFlowCssSupportsSource(
  String source, {
  required bool? Function(String source) declaration,
  bool? Function(String name, String argument)? feature,
}) {
  if (source.length > 65536) return null;
  try {
    final parser = _Parser(source, declaration, feature);
    final value = parser.condition(0);
    if (parser.space(parser.offset) != source.length) return null;
    return value;
  } on _InvalidSupportsSource {
    return null;
  }
}

class _Parser {
  _Parser(this.source, this.declaration, this.feature);
  final String source;
  final bool? Function(String) declaration;
  final bool? Function(String, String)? feature;
  int offset = 0, nodes = 0, scanned = 0;

  Never invalid() => throw const _InvalidSupportsSource();
  void node(int depth) {
    if (++nodes > 4096 || depth > 64) invalid();
  }

  int space(int start, {bool comments = true}) {
    var index = start;
    while (index < source.length) {
      if (++scanned > 1048576) invalid();
      if (const {' ', '\t', '\r', '\n', '\f'}.contains(source[index])) {
        index++;
      } else if (comments && source.startsWith('/*', index)) {
        final end = source.indexOf('*/', index + 2);
        if (end < 0) invalid();
        scanned += end + 2 - index;
        index = end + 2;
      } else {
        break;
      }
    }
    if (scanned > 1048576) invalid();
    return index;
  }

  bool? condition(int depth) {
    node(depth);
    offset = space(offset);
    final token = consumeFlowCssIdentifier(source, offset);
    if (token?.value.toLowerCase() == 'not') {
      final next = space(token!.end);
      if (next == token.end) invalid();
      offset = next;
      final value = operand(depth + 1);
      return value == null ? null : !value;
    }
    var result = operand(depth + 1);
    String? operation;
    while (true) {
      offset = space(offset);
      if (offset == source.length || source[offset] == ')') return result;
      final operator = consumeFlowCssIdentifier(source, offset);
      final name = operator?.value.toLowerCase();
      if (name != 'and' && name != 'or') invalid();
      if (operation != null && operation != name) invalid();
      operation = name;
      final next = space(operator!.end);
      if (next == operator.end) invalid();
      offset = next;
      final value = operand(depth + 1);
      result = result == null || value == null
          ? null
          : name == 'and'
          ? result && value
          : result || value;
    }
  }

  bool? operand(int depth) {
    node(depth);
    offset = space(offset);
    if (offset >= source.length) invalid();
    if (source[offset] == '(') {
      final start = offset;
      final end = componentEnd(start);
      final inside = space(start + 1);
      final property = consumeFlowCssIdentifier(source, inside);
      final colon = property == null ? inside : space(property.end);
      if (property != null && colon < end - 1 && source[colon] == ':') {
        offset = end;
        return declaration(source.substring(start, end));
      }
      // 只接纳不呈条件形状的括号扩展；已识别的声明／布尔结构不能失败后退化为假。
      final conditionShape =
          source[inside] == '(' ||
          property != null &&
              (const {
                    'not',
                    'and',
                    'or',
                  }.contains(property.value.toLowerCase()) ||
                  source[property.end] == '(');
      if (!conditionShape) {
        offset = end;
        return false;
      }
      offset = inside;
      final value = condition(depth + 1);
      if (space(offset) != end - 1) invalid();
      offset = end;
      return value;
    }
    final function = consumeFlowCssIdentifier(source, offset);
    if (function == null ||
        function.end >= source.length ||
        source[function.end] != '(' ||
        const {
          'not',
          'and',
          'or',
          'url',
        }.contains(function.value.toLowerCase())) {
      invalid();
    }
    offset = componentEnd(function.end);
    return feature == null
        ? false
        : feature!(
            function.value,
            source.substring(function.end + 1, offset - 1),
          );
  }

  int stringEnd(int start) {
    final quote = source[start];
    for (var index = start + 1; index < source.length; index++) {
      if (++scanned > 1048576) invalid();
      if (source[index] == r'\') {
        if (index + 1 >= source.length) invalid();
        final skipped =
            source[index + 1] == '\r' &&
                index + 2 < source.length &&
                source[index + 2] == '\n'
            ? 2
            : 1;
        index += skipped;
        scanned += skipped;
      } else if (source[index] == quote) {
        return index + 1;
      } else if (const {'\n', '\r', '\f'}.contains(source[index])) {
        invalid();
      }
    }
    return invalid();
  }

  // 原生 CSS 解析器会恢复部分 bad-url；源码边界不能让它经取反变成真。
  int urlEnd(int start) {
    var index = space(start + 1, comments: false);
    if (index >= source.length) invalid();
    if (source[index] == '"' || source[index] == "'") {
      index = space(stringEnd(index));
      if (index >= source.length || source[index] != ')') invalid();
      return index + 1;
    }
    for (; index < source.length; index++) {
      if (++scanned > 1048576) invalid();
      final char = source[index];
      if (char == ')') return index + 1;
      if (const {' ', '\t', '\r', '\n', '\f'}.contains(char)) {
        index = space(index, comments: false);
        if (index >= source.length || source[index] != ')') invalid();
        return index + 1;
      }
      if (char == '"' ||
          char == "'" ||
          char == '(' ||
          source.codeUnitAt(index) < 0x20 ||
          source.codeUnitAt(index) == 0x7f) {
        invalid();
      }
      if (char == r'\') {
        final escape = consumeFlowCssIdentifier(source, index);
        if (escape == null) invalid();
        scanned += escape.end - index - 1;
        index = escape.end - 1;
      }
    }
    return invalid();
  }

  int componentEnd(int start) {
    final stack = <String>[')'];
    const closers = {'(': ')', '[': ']', '{': '}'};
    for (var index = start + 1; index < source.length; index++) {
      if (++scanned > 1048576 || stack.length > 64) invalid();
      final char = source[index];
      if (source.startsWith('/*', index)) {
        final end = source.indexOf('*/', index + 2);
        if (end < 0) invalid();
        scanned += end + 1 - index;
        index = end + 1;
      } else if (char == '"' || char == "'") {
        index = stringEnd(index) - 1;
      } else if (consumeFlowCssIdentifier(source, index) case final token?) {
        scanned += token.end - index - 1;
        if (token.value.toLowerCase() == 'url' &&
            isFlowCssFunctionIdentifier(source, index, token.end)) {
          index = urlEnd(token.end) - 1;
        } else {
          index = token.end - 1;
        }
      } else if (closers.containsKey(char)) {
        stack.add(closers[char]!);
      } else if (const {')', ']', '}'}.contains(char)) {
        if (stack.last != char) invalid();
        stack.removeLast();
        if (stack.isEmpty) return index + 1;
      } else if (char == r'\') {
        invalid();
      }
    }
    return invalid();
  }
}
