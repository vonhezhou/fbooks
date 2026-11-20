import 'package:fbooks/application/reader/flow_css_identifier.dart';

/// CSS3 的 An+B 序列；序号从一开始，系数不受机器整数范围限制。
class FlowCssNthFormula {
  const FlowCssNthFormula(this.a, this.b);

  final BigInt a;
  final BigInt b;

  bool matches(int index) {
    if (index < 1) return false;
    final delta = BigInt.from(index) - b;
    if (a == BigInt.zero) return delta == BigInt.zero;
    return (delta == BigInt.zero || delta.sign == a.sign) &&
        delta.remainder(a) == BigInt.zero;
  }

  String get css {
    if (a == BigInt.zero) return '$b';
    final coefficient = a == BigInt.one
        ? ''
        : a == -BigInt.one
        ? '-'
        : '$a';
    final offset = b == BigInt.zero
        ? ''
        : b.isNegative
        ? '$b'
        : '+$b';
    return '${coefficient}n$offset';
  }
}

enum _TokenKind { integer, dimension, identifier, delimiter }

typedef _FormulaToken = ({
  _TokenKind kind,
  String value,
  String? unit,
  bool spaced,
});

final _integer = RegExp(r'[+-]?[0-9]+');
final _unit = RegExp(r'^(-?)n(?:-([0-9]*))?$');
const _space = {' ', '\t', '\r', '\n', '\f'};

// 只消费 An+B 可能使用的 CSS token；其他数值类型／标点及转义仍未开放。
List<_FormulaToken>? _tokens(String source) {
  final result = <_FormulaToken>[];
  var index = 0;
  var spaced = false;
  while (index < source.length) {
    if (_space.contains(source[index])) {
      spaced = true;
      index++;
      continue;
    }
    if (source.startsWith('/*', index)) {
      final end = source.indexOf('*/', index + 2);
      if (end < 0) {
        return null;
      }
      index = end + 2;
      continue;
    }
    final number = _integer.matchAsPrefix(source, index);
    if (number != null) {
      final unit = consumeFlowCssIdentifier(source, number.end);
      if (unit != null &&
          source.substring(number.end, unit.end).contains(r'\')) {
        return null;
      }
      result.add((
        kind: unit == null ? _TokenKind.integer : _TokenKind.dimension,
        value: number[0]!,
        unit: unit?.value,
        spaced: spaced,
      ));
      index = unit?.end ?? number.end;
    } else {
      final identifier = consumeFlowCssIdentifier(source, index);
      if (identifier != null) {
        if (source.substring(index, identifier.end).contains(r'\')) {
          return null;
        }
        result.add((
          kind: _TokenKind.identifier,
          value: identifier.value,
          unit: null,
          spaced: spaced,
        ));
        index = identifier.end;
      } else if (source[index] == '+' || source[index] == '-') {
        result.add((
          kind: _TokenKind.delimiter,
          value: source[index++],
          unit: null,
          spaced: spaced,
        ));
      } else {
        return null;
      }
    }
    if (result.length > 4) {
      return null;
    }
    spaced = false;
  }
  return result;
}

bool _signed(_FormulaToken token) =>
    token.value.startsWith('+') || token.value.startsWith('-');

/// 按 CSS token 解析有界 An+B；注释不合并标识符，of-selector 与转义仍不支持。
FlowCssNthFormula? parseFlowCssNthFormula(String source) {
  if (source.length > 4096) {
    return null;
  }
  final tokens = _tokens(source);
  if (tokens == null || tokens.isEmpty) {
    return null;
  }
  var index = 0;
  final plus =
      tokens.first.kind == _TokenKind.delimiter && tokens.first.value == '+';
  if (plus) {
    index++;
    if (tokens.length == 1 ||
        tokens[index].spaced ||
        tokens[index].kind != _TokenKind.identifier ||
        tokens[index].value.startsWith('-')) {
      return null;
    }
  }
  final first = tokens[index++];
  if (first.kind == _TokenKind.integer) {
    return index == tokens.length
        ? FlowCssNthFormula(BigInt.zero, BigInt.parse(first.value))
        : null;
  }
  if (first.kind != _TokenKind.identifier &&
      first.kind != _TokenKind.dimension) {
    return null;
  }
  final value = flowCssAsciiLowercase(first.unit ?? first.value);
  if (value == 'odd' || value == 'even') {
    return !plus &&
            first.kind == _TokenKind.identifier &&
            index == tokens.length
        ? FlowCssNthFormula(
            BigInt.two,
            value == 'odd' ? BigInt.one : BigInt.zero,
          )
        : null;
  }
  final match = _unit.firstMatch(value);
  if (match == null ||
      match.end != value.length ||
      first.kind == _TokenKind.dimension && match[1] == '-') {
    return null;
  }
  final a = first.kind == _TokenKind.dimension
      ? BigInt.parse(first.value)
      : match[1] == '-'
      ? -BigInt.one
      : BigInt.one;
  final suffix = match[2];
  final remaining = tokens.length - index;
  if (suffix != null && suffix.isNotEmpty) {
    return remaining == 0 ? FlowCssNthFormula(a, -BigInt.parse(suffix)) : null;
  }
  if (suffix == '') {
    if (remaining != 1 ||
        tokens[index].kind != _TokenKind.integer ||
        _signed(tokens[index])) {
      return null;
    }
    return FlowCssNthFormula(a, -BigInt.parse(tokens[index].value));
  }
  if (remaining == 0) {
    return FlowCssNthFormula(a, BigInt.zero);
  }
  if (remaining == 1 &&
      tokens[index].kind == _TokenKind.integer &&
      _signed(tokens[index])) {
    return FlowCssNthFormula(a, BigInt.parse(tokens[index].value));
  }
  if (remaining == 2 &&
      tokens[index].kind == _TokenKind.delimiter &&
      tokens[index + 1].kind == _TokenKind.integer &&
      !_signed(tokens[index + 1])) {
    final b = BigInt.parse(tokens[index + 1].value);
    return FlowCssNthFormula(a, tokens[index].value == '-' ? -b : b);
  }
  return null;
}
