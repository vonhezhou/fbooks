import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:source_span/source_span.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';

final _scientificNumber = RegExp(r'[eE][+-]?\d');

css.Expression? _numericTerm(String source, SourceSpan span) {
  final number = parseFlowCssNumber(source);
  if (number != null) {
    // 保留 number token 身份，不能把指数值改写成 counter 等属性所需的 integer。
    return css.NumberTerm(number, number.toString(), span);
  }
  final length = parseFlowCssLength(source, allowNegative: true);
  if (length == null) return null;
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
        final candidate = _scientificNumber.hasMatch(source)
            ? _numericTerm(source, combined)
            : null;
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
  @override
  void visitExpressions(css.Expressions node) {
    final restored = restoreFlowCssNumericTerms(node);
    if (restored != null) {
      node.expressions
        ..clear()
        ..addAll(restored);
    }
    super.visitExpressions(node);
  }
}
