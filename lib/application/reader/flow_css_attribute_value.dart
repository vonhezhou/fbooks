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
    this.anyNamespace = false,
  });
  final String name;
  final String operator;
  final String? value;
  final int end;
  final String? flag;
  final int? flagOffset;
  final bool requiresProtection;
  final bool anyNamespace;
}

const _space = {' ', '\t', '\r', '\n', '\f'};
int _skip(String source, int index, {bool whitespace = true}) {
  while (index < source.length) {
    if (whitespace && _space.contains(source[index])) {
      index++;
    } else if (source.startsWith('/*', index)) {
      final end = source.indexOf('*/', index + 2);
      if (end < 0) {
        return source.length;
      }
      index = end + 2;
    } else {
      break;
    }
  }
  return index;
}

bool _requiresProtection(String source) =>
    source.contains(r'\') || source.contains('/*');

/// 无前缀／空前缀／通配前缀字段；标识符与引号值分别只解码一次。
FlowCssAttributeValue? parseFlowCssAttributeValue(String source, int start) {
  if (start < 0 || start >= source.length || source[start] != '[') {
    return null;
  }
  var index = _skip(source, start + 1);
  final anyNamespace = source.startsWith('*', index);
  if (anyNamespace) {
    final separator = skipFlowCssComments(source, index + 1);
    if (separator == null || !source.startsWith('|', separator)) {
      return null;
    }
    index = separator;
  }
  final explicitNamespace = source.startsWith('|', index);
  if (explicitNamespace) {
    final next = skipFlowCssComments(source, index + 1);
    if (next == null) {
      return null;
    }
    index = next;
  }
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
      anyNamespace: anyNamespace,
      requiresProtection:
          explicitNamespace ||
          _requiresProtection(source.substring(start, index + 1)),
    );
  }
  final String operator;
  if (source[index] == '=') {
    operator = '=';
    index++;
  } else if (const {'~', '|', '^', r'$', '*'}.contains(source[index])) {
    final end = _skip(source, index + 1, whitespace: false);
    if (end >= source.length || source[end] != '=') {
      return null;
    }
    operator = '${source[index]}=';
    index = end + 1;
  } else {
    return null;
  }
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
    anyNamespace: anyNamespace,
    requiresProtection:
        explicitNamespace ||
        _requiresProtection(source.substring(start, index + 1)) ||
        quoted && value != raw,
  );
}
