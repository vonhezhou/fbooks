import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';

class FlowCssAttributeValue {
  const FlowCssAttributeValue({
    required this.name,
    required this.operator,
    required this.value,
    required this.end,
    this.flag,
    this.flagOffset,
    this.requiresProtection = false,
  });
  final String name;
  final String operator;
  final String? value;
  final int end;
  final String? flag;
  final int? flagOffset;
  final bool requiresProtection;
}

const _space = {' ', '\t', '\r', '\n', '\f'};
int _skip(String source, int index) {
  while (index < source.length && _space.contains(source[index])) {
    index++;
  }
  return index;
}

/// 完整非命名空间属性字段；标识符与引号值分别只解码一次。
FlowCssAttributeValue? parseFlowCssAttributeValue(String source, int start) {
  if (start < 0 || start >= source.length || source[start] != '[') {
    return null;
  }
  var index = _skip(source, start + 1);
  final name = consumeFlowCssIdentifier(source, index);
  if (name == null) {
    return null;
  }
  index = _skip(source, name.end);
  if (index >= source.length || index - start >= 65536) {
    return null;
  }
  if (source[index] == ']') {
    return FlowCssAttributeValue(
      name: name.value,
      operator: '',
      value: null,
      end: index + 1,
      requiresProtection: source.substring(start, index + 1).contains(r'\'),
    );
  }
  final operatorStart = index;
  if (source[index] == '=') {
    index++;
  } else if (const {'~', '|', '^', r'$', '*'}.contains(source[index]) &&
      index + 1 < source.length &&
      source[index + 1] == '=') {
    index += 2;
  } else {
    return null;
  }
  final operator = source.substring(operatorStart, index);
  index = _skip(source, index);
  if (index >= source.length) {
    return null;
  }
  final valueStart = index;
  final quoted = source[index] == '"' || source[index] == "'";
  String? identifierValue;
  if (quoted) {
    final end = consumeFlowCssStringEnd(
      source,
      index,
      limit: 65536 - (index - start),
    );
    if (end == null) {
      return null;
    }
    index = end;
  } else {
    final token = consumeFlowCssIdentifier(source, index);
    if (token == null) {
      return null;
    }
    identifierValue = token.value;
    index = token.end;
  }
  final valueEnd = index;
  index = _skip(source, index);
  String? flag;
  int? flagOffset;
  final flagToken = consumeFlowCssIdentifier(source, index);
  if (flagToken != null &&
      const {'i', 'I', 's', 'S'}.contains(flagToken.value)) {
    flag = flagToken.value.toLowerCase();
    flagOffset = index;
    index = _skip(source, flagToken.end);
  }
  if (index >= source.length ||
      source[index] != ']' ||
      index - start >= 65536) {
    return null;
  }
  final raw = source.substring(
    valueStart + (quoted ? 1 : 0),
    valueEnd - (quoted ? 1 : 0),
  );
  final value = quoted
      ? decodeFlowCssStringContent(
          String.fromCharCodes(
            raw.runes.map(
              (code) =>
                  code == 0 || code >= 0xd800 && code <= 0xdfff ? 0xfffd : code,
            ),
          ),
        )
      : identifierValue!;
  return FlowCssAttributeValue(
    name: name.value,
    operator: operator,
    value: value,
    end: index + 1,
    flag: flag,
    flagOffset: flagOffset,
    requiresProtection:
        source.substring(start, index + 1).contains(r'\') ||
        quoted && (value != raw || raw.contains('/*')),
  );
}
