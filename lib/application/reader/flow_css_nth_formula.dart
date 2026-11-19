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

final _integer = RegExp(r'^[+-]?[0-9]+$');
final _formula = RegExp(
  r'^([+-]?)([0-9]*)n(?:[ \t\r\n\f]*([+-])[ \t\r\n\f]*([0-9]+))?$',
);
final _leadingSpace = RegExp(r'^[ \t\r\n\f]+');
final _trailingSpace = RegExp(r'[ \t\r\n\f]+$');

/// 不接受 of-selector、转义或内部注释；共享选择器边界继续保留这些限制。
FlowCssNthFormula? parseFlowCssNthFormula(String source) {
  if (source.length > 4096) return null;
  final value = source
      .replaceFirst(_leadingSpace, '')
      .replaceFirst(_trailingSpace, '')
      .toLowerCase();
  if (value == 'odd') return FlowCssNthFormula(BigInt.two, BigInt.one);
  if (value == 'even') return FlowCssNthFormula(BigInt.two, BigInt.zero);
  if (_integer.firstMatch(value)?.end == value.length) {
    return FlowCssNthFormula(BigInt.zero, BigInt.parse(value));
  }
  final match = _formula.firstMatch(value);
  if (match == null || match.end != value.length) return null;
  var a = BigInt.parse(match[2]!.isEmpty ? '1' : match[2]!);
  if (match[1] == '-') a = -a;
  var b = BigInt.parse(match[4] ?? '0');
  if (match[3] == '-') b = -b;
  return FlowCssNthFormula(a, b);
}
