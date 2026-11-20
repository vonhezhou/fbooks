final _escape = RegExp(
  r'\\(?:[0-9a-fA-F]{1,6}(?:\r\n|[ \t\r\n\f])?|\r\n|[\s\S])',
);

/// 引号字符串的完整边界；十六进制终止空白及续行中的 CRLF 视为一个换行。
int? consumeFlowCssStringEnd(String source, int start, {int limit = 65536}) {
  final token = consumeFlowCssStringToken(source, start, limit: limit);
  return token != null && token.valid ? token.end : null;
}

/// 损坏字符串停在未转义换行之前；EOF 或预算不足仍不猜测完整边界。
({int end, bool valid})? consumeFlowCssStringToken(
  String source,
  int start, {
  int limit = 65536,
}) {
  if (start < 0 ||
      start >= source.length ||
      source[start] != '"' && source[start] != "'") {
    return null;
  }
  final quote = source[start];
  var index = start + 1;
  while (index < source.length && index - start < limit) {
    final char = source[index++];
    if (char == quote) {
      return (end: index, valid: true);
    }
    if (const {'\r', '\n', '\f'}.contains(char)) {
      return (end: index - 1, valid: false);
    }
    if (char != r'\') {
      continue;
    }
    if (index >= source.length) {
      return null;
    }
    var digits = 0;
    while (index < source.length && digits < 6) {
      final code = source.codeUnitAt(index);
      if (!(code >= 0x30 && code <= 0x39 ||
          code >= 0x41 && code <= 0x46 ||
          code >= 0x61 && code <= 0x66)) {
        break;
      }
      digits++;
      index++;
    }
    if (digits == 0 ||
        index < source.length &&
            const {' ', '\t', '\r', '\n', '\f'}.contains(source[index])) {
      if (source[index] == '\r' &&
          index + 1 < source.length &&
          source[index + 1] == '\n') {
        index++;
      }
      index++;
    }
  }
  return null;
}

/// 已移除引号的 CSS 字符串内容；续行不产生字符，无效标量替换为 U+FFFD。
String decodeFlowCssStringContent(String value) =>
    value.replaceAllMapped(_escape, (match) {
      final escaped = match[0]!.substring(1);
      if (const {'\r', '\n', '\r\n', '\f'}.contains(escaped)) return '';
      if (RegExp(r'^[0-9a-fA-F]').hasMatch(escaped)) {
        final code = int.parse(escaped.trim(), radix: 16);
        return String.fromCharCode(
          code == 0 || code > 0x10ffff || code >= 0xd800 && code <= 0xdfff
              ? 0xfffd
              : code,
        );
      }
      return escaped;
    });

String serializeFlowCssString(String value) {
  final output = StringBuffer('"');
  for (final code in value.runes) {
    if (code == 0 || code >= 0xd800 && code <= 0xdfff) {
      output.write('\uFFFD');
    } else if (code == 0x22 || code == 0x5c || code < 0x20 || code == 0x7f) {
      output.write('\\${code.toRadixString(16)} ');
    } else {
      output.writeCharCode(code);
    }
  }
  output.write('"');
  return output.toString();
}

/// URL 内容按完整边界跳过，未加引号的注释状路径也不能作为 CSS 注释处理。
int? consumeFlowCssUrlEnd(String source, int start) {
  for (var index = start; index < source.length; index++) {
    final char = source[index];
    if (char == r'\') {
      index++;
    } else if (char == '"' || char == "'") {
      final end = consumeFlowCssStringEnd(source, index, limit: source.length);
      if (end == null) return null;
      index = end - 1;
    } else if (char == ')') {
      return index + 1;
    }
  }
  return null;
}
