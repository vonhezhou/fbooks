import 'package:fbooks/application/reader/flow_css_identifier.dart';

enum FlowCssAttributeCase { insensitive, sensitive }

class FlowCssAttributeCaseToken {
  const FlowCssAttributeCaseToken(this.mode, this.flagOffset, this.end);
  final FlowCssAttributeCase mode;
  final int flagOffset;
  final int end;
}

const _space = {' ', '\t', '\r', '\n', '\f'};

int _skipSpace(String source, int index) {
  while (index < source.length && _space.contains(source[index])) {
    index++;
  }
  return index;
}

/// 只识别完整非命名空间属性中的 i／s；转义和内部注释继续留在受控范围外。
FlowCssAttributeCaseToken? parseFlowCssAttributeCase(String source, int start) {
  if (start < 0 || start >= source.length || source[start] != '[') return null;
  var index = _skipSpace(source, start + 1);
  final name = consumeFlowCssIdentifier(source, index);
  if (name == null || source.substring(index, name.end).contains(r'\')) {
    return null;
  }
  index = _skipSpace(source, name.end);
  if (index >= source.length) return null;
  if (source[index] == '=') {
    index++;
  } else if (const {'~', '|', '^', r'$', '*'}.contains(source[index]) &&
      index + 1 < source.length &&
      source[index + 1] == '=') {
    index += 2;
  } else {
    return null;
  }
  index = _skipSpace(source, index);
  if (index >= source.length) return null;
  if (source[index] == '"' || source[index] == "'") {
    final quote = source[index++];
    while (index < source.length && source[index] != quote) {
      if (source[index] == r'\' ||
          const {'\n', '\r', '\f'}.contains(source[index]) ||
          index - start >= 65536) {
        return null;
      }
      index++;
    }
    if (index >= source.length) return null;
    index++;
  } else {
    final value = consumeFlowCssIdentifier(source, index);
    if (value == null || source.substring(index, value.end).contains(r'\')) {
      return null;
    }
    index = value.end;
  }
  index = _skipSpace(source, index);
  if (index >= source.length ||
      !const {'i', 'I', 's', 'S'}.contains(source[index])) {
    return null;
  }
  final flagOffset = index;
  final mode = source[index].toLowerCase() == 'i'
      ? FlowCssAttributeCase.insensitive
      : FlowCssAttributeCase.sensitive;
  index = _skipSpace(source, index + 1);
  if (index >= source.length ||
      source[index] != ']' ||
      index - start >= 65536 ||
      source.substring(start, index + 1).contains('/*')) {
    return null;
  }
  return FlowCssAttributeCaseToken(mode, flagOffset, index + 1);
}

final _asciiUpper = RegExp(r'[A-Z]');

/// Selectors 的 i 标志只折叠 ASCII A–Z，保留其他 Unicode 字符及代理对。
String flowCssAsciiLowercase(String value) => value.replaceAllMapped(
  _asciiUpper,
  (match) => String.fromCharCode(match[0]!.codeUnitAt(0) + 32),
);
