final _escape = RegExp(
  r'\\(?:[0-9a-fA-F]{1,6}(?:\r\n|[ \t\r\n\f])?|\r\n|[\s\S])',
);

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
