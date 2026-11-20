import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:source_span/source_span.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';

class FlowCssProtectedNumericToken {
  const FlowCssProtectedNumericToken({
    required this.number,
    required this.source,
    required this.end,
    this.unit,
  });
  final String number;
  final String source;
  final String? unit;
  final int end;
  bool get percentage => unit == null;
  String get placeholder => percentage ? '0%' : '0px';

  css.Expression restore(SourceSpan? span) {
    final value = parseFlowCssNumber(number);
    final length = value == null
        ? null
        : percentage
        ? FlowLength(value, FlowLengthUnit.percent)
        : flowCssLengthForUnit(value, unit!, allowNegative: true);
    // 多余百分号、未知单位及非有限值保留无效原文，不伪造合法的零。
    if (length == null) return css.LiteralTerm(source, source, span);
    return _lengthTerm(length, span);
  }
}

FlowCssProtectedNumericToken? consumeFlowCssProtectedNumericToken(
  String source,
  int start,
) {
  if (start < 0 || start >= source.length) return null;
  if (start > 0) {
    final previous = source.codeUnitAt(start - 1);
    final separateNumber = const {'+', '-', '.'}.contains(source[start]);
    if (previous >= 0x80 ||
        !separateNumber && previous >= 0x30 && previous <= 0x39 ||
        previous >= 0x41 && previous <= 0x5a ||
        previous >= 0x61 && previous <= 0x7a ||
        const {0x23, 0x2b, 0x2d, 0x2e, 0x5c, 0x5f}.contains(previous)) {
      return null;
    }
  }
  final number = consumeFlowCssNumberToken(source, start);
  if (number == null || number.end >= source.length) return null;
  if (source[number.end] == '%') {
    var end = number.end + 1;
    while (end < source.length && source[end] == '%') {
      end++;
    }
    if (!number.text.toLowerCase().contains('e') && end == number.end + 1) {
      return null;
    }
    return FlowCssProtectedNumericToken(
      number: source.substring(start, end - 1),
      source: source.substring(start, end),
      end: end,
    );
  }
  final unit = consumeFlowCssIdentifier(source, number.end);
  if (unit == null || !source.substring(number.end, unit.end).contains(r'\')) {
    return null;
  }
  return FlowCssProtectedNumericToken(
    number: number.text,
    unit: unit.value,
    source: source.substring(start, unit.end),
    end: unit.end,
  );
}

css.Expression _lengthTerm(FlowLength length, SourceSpan? span) {
  final text = length.value.toString();
  return switch (length.unit) {
    FlowLengthUnit.pixels => css.LengthTerm(length.value, text, span),
    FlowLengthUnit.em => css.EmTerm(length.value, text, span),
    FlowLengthUnit.rootEm => css.RemTerm(
      length.value,
      text,
      span,
      css.TokenKind.UNIT_REM,
    ),
    FlowLengthUnit.percent => css.PercentageTerm(length.value, text, span),
  };
}

css.Expression? _numericTerm(String source, SourceSpan span) {
  final number = parseFlowCssNumber(source);
  if (number != null) {
    // 保留 number token 身份，不能把指数值改写成 counter 等属性所需的 integer。
    return css.NumberTerm(number, number.toString(), span);
  }
  final length = parseFlowCssLength(source, allowNegative: true);
  if (length == null) return null;
  return _lengthTerm(length, span);
}

/// 只恢复同一连续源码 token；普通表达式不构建替代列表。
List<css.Expression>? restoreFlowCssNumericTerms(css.Expressions node) {
  final terms = node.expressions;
  List<css.Expression>? restored;
  for (var index = 0; index < terms.length; index++) {
    final term = terms[index];
    var span = term.span;
    var end = index;
    css.Expression? numeric;
    if (term is css.NumberTerm && span != null) {
      for (
        var next = index + 1;
        next < terms.length && next <= index + 2;
        next++
      ) {
        final part = terms[next].span;
        if (part == null || span!.end.offset != part.start.offset) break;
        var combined = span.union(part);
        span = combined;
        // 依赖可能丢弃百分号，必须按完整 token 校验，不能将坏维度变成合法数值。
        if (combined is FileSpan) {
          final file = combined.file;
          var end = combined.end.offset;
          while (end < file.length && file.getText(end, end + 1) == '%') {
            end++;
          }
          combined = file.span(combined.start.offset, end);
        }
        final source = combined.text;
        final candidate = _numericTerm(source, combined);
        if (candidate != null) {
          numeric = candidate;
          end = next;
        }
      }
    }
    if (numeric == null) {
      restored?.add(term);
    } else {
      restored ??= terms.take(index).toList();
      restored.add(numeric);
    }
    index = end;
  }
  return restored;
}

class FlowCssNumericTermNormalizer extends css.Visitor {
  FlowCssNumericTermNormalizer({this.tokens = const {}});
  final Map<int, FlowCssProtectedNumericToken> tokens;
  @override
  void visitExpressions(css.Expressions node) {
    for (var index = 0; index < node.expressions.length; index++) {
      final term = node.expressions[index];
      final token = tokens[term.span?.start.offset];
      if (token != null) node.expressions[index] = token.restore(term.span);
    }
    final restored = restoreFlowCssNumericTerms(node);
    if (restored != null) {
      node.expressions
        ..clear()
        ..addAll(restored);
    }
    super.visitExpressions(node);
  }
}
