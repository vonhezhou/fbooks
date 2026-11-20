import 'package:fbooks/application/reader/flow_css_string.dart';

/// CSS 输入先替换原始 NUL；保持 UTF-16 长度，供源码 span 与保护片段共用。
String normalizeFlowCssNulls(String source) =>
    source.replaceAll('\u0000', '\uFFFD');

/// 只消费 token 间完整注释，不跳过真实空白，不合并标识符。
int? skipFlowCssComments(String source, int start) {
  if (start < 0 || start > source.length) {
    return null;
  }
  var index = start;
  while (source.startsWith('/*', index)) {
    final end = source.indexOf('*/', index + 2);
    if (end < 0) {
      return null;
    }
    index = end + 2;
  }
  return index;
}

/// CSS Syntax 的标识符消费；end 是原始 UTF-16 源码位置。
({String value, int end})? consumeFlowCssIdentifier(String source, int start) {
  bool escapeAt(int i) =>
      i + 1 < source.length &&
      source[i] == r'\' &&
      !const {'\n', '\r', '\f'}.contains(source[i + 1]);
  bool nameStart(int i) =>
      i < source.length && _nameStartCode(source.codeUnitAt(i));
  if (start >= source.length) return null;
  final begins = source[start] == '-'
      ? nameStart(start + 1) ||
            start + 1 < source.length && source[start + 1] == '-' ||
            escapeAt(start + 1)
      : nameStart(start) || escapeAt(start);
  if (!begins) return null;
  final result = StringBuffer();
  var i = start;
  while (i < source.length) {
    final char = source[i];
    final codeUnit = source.codeUnitAt(i);
    if (_nameStartCode(codeUnit) ||
        codeUnit == 0x2d ||
        codeUnit >= 0x30 && codeUnit <= 0x39) {
      result.write(char);
      i++;
    } else if (escapeAt(i)) {
      i++;
      final hexStart = i;
      while (i < source.length &&
          i - hexStart < 6 &&
          _hex(source.codeUnitAt(i))) {
        i++;
      }
      if (i > hexStart) {
        final code = int.parse(source.substring(hexStart, i), radix: 16);
        result.writeCharCode(
          code == 0 || code > 0x10ffff || code >= 0xd800 && code <= 0xdfff
              ? 0xfffd
              : code,
        );
        if (i < source.length && _space(source[i])) {
          if (source[i] == '\r' &&
              i + 1 < source.length &&
              source[i + 1] == '\n') {
            i++;
          }
          i++;
        }
      } else {
        result.write(source[i++]);
      }
    } else {
      break;
    }
  }
  return (
    value: String.fromCharCodes(
      result.toString().runes.map(
        (code) => code >= 0xd800 && code <= 0xdfff ? 0xfffd : code,
      ),
    ),
    end: i,
  );
}

/// hash、at-keyword 和 dimension 后缀不是独立的 function-token 名称。
bool isFlowCssFunctionIdentifier(String source, int start, int end) {
  if (end >= source.length || source[end] != '(') return false;
  if (start == 0) return true;
  final previous = source.codeUnitAt(start - 1);
  return !(previous >= 0x30 && previous <= 0x39) &&
      previous != 0x23 &&
      previous != 0x40;
}

String? parseFlowCssIdentifier(String source) {
  final start = skipFlowCssSpace(source, 0);
  final token = consumeFlowCssIdentifier(source, start);
  if (token == null || skipFlowCssSpace(source, token.end) != source.length) {
    return null;
  }
  return token.value;
}

int skipFlowCssSpace(String source, int start) {
  var i = start;
  while (i < source.length) {
    if (_space(source[i])) {
      i++;
      continue;
    }
    if (source.startsWith('/*', i)) {
      final end = source.indexOf('*/', i + 2);
      if (end < 0) return source.length;
      i = end + 2;
      continue;
    }
    break;
  }
  return i;
}

String trimFlowCssWhitespace(String source) {
  var start = 0, end = source.length;
  while (start < end && _space(source[start])) {
    start++;
  }
  while (end > start && _space(source[end - 1])) {
    end--;
  }
  return start == 0 && end == source.length
      ? source
      : source.substring(start, end);
}

({String value, bool important}) splitFlowCssDeclarationPriority(String raw) {
  if (!raw.contains('!') && !raw.contains('/*') && !raw.contains(r'\')) {
    return (value: trimFlowCssWhitespace(raw), important: false);
  }
  final output = StringBuffer();
  final stack = <String>[];
  const pairs = {')': '(', ']': '[', '}': '{'};
  var copied = 0, bang = -1, prefixEnd = 0, tokenEnd = 0;
  for (var index = 0; index < raw.length; index++) {
    final char = raw[index];
    if (raw.startsWith('/*', index)) {
      final close = raw.indexOf('*/', index + 2);
      if (stack.isEmpty) {
        output.write(raw.substring(copied, index));
        output.write(' ');
        copied = close < 0 ? raw.length : close + 2;
        index = copied - 1;
      } else {
        index = close < 0 ? raw.length : close + 1;
      }
    } else if (char == '"' || char == "'") {
      final end = consumeFlowCssStringEnd(raw, index, limit: raw.length);
      if (end == null) {
        return (value: trimFlowCssWhitespace(raw), important: false);
      }
      tokenEnd = output.length + end - copied;
      index = end - 1;
    } else if (consumeFlowCssIdentifier(raw, index) case final identifier?) {
      // 完整标识符内的转义感叹号不是优先级标点。
      var end = identifier.end;
      if (flowCssAsciiLowercase(identifier.value) == 'url' &&
          end < raw.length &&
          raw[end] == '(') {
        final urlEnd = consumeFlowCssUrlEnd(raw, end + 1);
        if (urlEnd == null) {
          return (value: trimFlowCssWhitespace(raw), important: false);
        }
        end = urlEnd;
      }
      tokenEnd = output.length + end - copied;
      index = end - 1;
    } else if (const {'(', '[', '{'}.contains(char)) {
      stack.add(char);
      tokenEnd = output.length + index + 1 - copied;
    } else if (pairs.containsKey(char)) {
      if (stack.isEmpty || stack.last != pairs[char]) {
        return (value: trimFlowCssWhitespace(raw), important: false);
      }
      stack.removeLast();
      tokenEnd = output.length + index + 1 - copied;
    } else if (char == '!' && stack.isEmpty) {
      bang = output.length + index - copied;
      prefixEnd = tokenEnd;
      tokenEnd = bang + 1;
    } else if (!_space(char)) {
      tokenEnd = output.length + index + 1 - copied;
    }
  }
  output.write(raw.substring(copied));
  if (stack.isNotEmpty) {
    return (value: trimFlowCssWhitespace(raw), important: false);
  }
  final value = output.toString();
  final start = skipFlowCssSpace(value, 0);
  if (bang >= 0 && stack.isEmpty) {
    final keyword = consumeFlowCssIdentifier(
      value,
      skipFlowCssSpace(value, bang + 1),
    );
    if (keyword != null &&
        flowCssAsciiLowercase(keyword.value) == 'important' &&
        skipFlowCssSpace(value, keyword.end) == value.length) {
      return (
        value: value.substring(start, prefixEnd < start ? start : prefixEnd),
        important: true,
      );
    }
  }
  return (
    value: value.substring(start, tokenEnd < start ? start : tokenEnd),
    important: false,
  );
}

bool _space(String char) => const {' ', '\t', '\r', '\n', '\f'}.contains(char);
bool _nameStartCode(int code) =>
    code == 0x5f ||
    code >= 0x80 ||
    code >= 0x41 && code <= 0x5a ||
    code >= 0x61 && code <= 0x7a;
bool _hex(int code) =>
    code >= 0x30 && code <= 0x39 ||
    code >= 0x41 && code <= 0x46 ||
    code >= 0x61 && code <= 0x66;

/// 不把已解码的空格、括号或分隔符直接写入规则头／值，避免改变 CSS 结构。
String serializeFlowCssIdentifier(String value) {
  final codes = value.runes.toList();
  final result = StringBuffer();
  for (var i = 0; i < codes.length; i++) {
    final code = codes[i];
    final digit = code >= 0x30 && code <= 0x39;
    final plain =
        code >= 0x80 ||
        code == 0x2d ||
        code == 0x5f ||
        digit ||
        code >= 0x41 && code <= 0x5a ||
        code >= 0x61 && code <= 0x7a;
    if (code == 0 || code >= 0xd800 && code <= 0xdfff) {
      result.write('\uFFFD');
    } else if (plain &&
        !(digit && (i == 0 || i == 1 && codes[0] == 0x2d)) &&
        !(code == 0x2d && codes.length == 1)) {
      result.writeCharCode(code);
    } else {
      result.write('\\${code.toRadixString(16)} ');
    }
  }
  return result.toString();
}

final _asciiUpper = RegExp(r'[A-Z]');

/// CSS 的 ASCII 比较只折叠 A–Z，保留其他 Unicode 字符及代理对。
String flowCssAsciiLowercase(String value) => value.replaceAllMapped(
  _asciiUpper,
  (match) => String.fromCharCode(match[0]!.codeUnitAt(0) + 32),
);
