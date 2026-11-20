import 'package:csslib/visitor.dart' as css;
import 'package:source_span/source_span.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_image_value.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';

final _scientificNumber = RegExp(r'[eE][+-]?\d');

/// 保留原始十六进制色值的 CSS 打印器，供清理与受控级联共用。
class FlowCssPrinter extends css.CssPrinter {
  @override
  void visitExpressions(css.Expressions node) {
    final terms = node.expressions;
    css.Expressions? restored;
    for (var index = 0; index < terms.length; index++) {
      final term = terms[index];
      var span = term.span;
      var lengthSpan = span;
      var end = index;
      String? length;
      if (term is css.NumberTerm && span != null) {
        // csslib 将科学计数维度拆成最多三个相邻项；只恢复同一连续源码 token。
        for (
          var next = index + 1;
          next < terms.length && next <= index + 2;
          next++
        ) {
          final part = terms[next].span;
          if (part == null || span!.end.offset != part.start.offset) break;
          var combined = span.union(part);
          span = combined;
          // 原生可能丢弃百分号；补全源码 token 后校验，不能把非法维度恢复为有效长度。
          if (combined is FileSpan) {
            final file = combined.file;
            var end = combined.end.offset;
            while (end < file.length && file.getText(end, end + 1) == '%') {
              end++;
            }
            combined = file.span(combined.start.offset, end);
          }
          final source = combined.text;
          if (_scientificNumber.hasMatch(source) &&
              parseFlowCssLength(source, allowNegative: true) != null) {
            length = source;
            lengthSpan = combined;
            end = next;
          }
        }
      }
      if (length == null) {
        restored?.add(term);
      } else {
        restored ??= css.Expressions(node.span)
          ..expressions.addAll(terms.take(index));
        restored.add(css.LiteralTerm(length, length, lengthSpan));
      }
      index = end;
    }
    super.visitExpressions(restored ?? node);
  }

  @override
  void visitSelectorGroup(css.SelectorGroup node) {
    final original = flowCssSelectorGroupSource(node);
    if (original == null) {
      super.visitSelectorGroup(node);
      return;
    }
    final texts = flowCssSelectorGroupTexts(node);
    emit(texts?.join(', ') ?? original);
  }

  @override
  void visitSelector(css.Selector node) {
    final original = flowCssSelectorSource(node);
    if (original != null) {
      // 未支持的形状保留源码，不能让原生打印器把注释误写成后代关系。
      emit(flowCssSelectorText(node) ?? original);
    } else {
      super.visitSelector(node);
    }
  }

  @override
  void visitImportDirective(css.ImportDirective node) {
    final reference = node is FlowCssImportDirective
        ? node.import
        : decodeFlowCssImportReference(node.import, node.span.text);
    emit('@import ${serializeFlowCssString(reference)}');
    if (node.mediaQueries.isNotEmpty) emit(' ');
    emitMediaQueries(node.mediaQueries);
    emit(';');
  }

  @override
  void visitUriTerm(css.UriTerm node) {
    final reference = node is FlowCssImageUriTerm
        ? node.text
        : decodeFlowCssImageUrlBody(node.text);
    emit('url(${serializeFlowCssString(reference)})');
  }

  @override
  void visitMediaDirective(css.MediaDirective node) {
    final condition = switch (node) {
      FlowCssSupportsRule() => ('supports', node.conditionText),
      FlowCssMediaRule() => ('media', node.conditionText),
      _ => null,
    };
    if (condition != null) {
      emit('@${condition.$1} ${condition.$2} {');
      for (final rule in node.rules) {
        rule.visit(this);
      }
      emit('}');
    } else {
      super.visitMediaDirective(node);
    }
  }

  @override
  void visitRuleSet(css.RuleSet node) {
    if (node is FlowCssCounterStyleRule) {
      emit('@counter-style ${serializeFlowCssIdentifier(node.name)} {');
      node.declarationGroup.visit(this);
      emit('}');
    } else {
      super.visitRuleSet(node);
    }
  }

  @override
  void visitHexColorTerm(css.HexColorTerm node) {
    final original = node.span?.text;
    // csslib 的旧式压缩会把四位 CSS RGBA 当作两通道十六进制，保留原词法。
    if (original != null && RegExp(r'^#[0-9a-fA-F]+$').hasMatch(original)) {
      emit(original);
    } else {
      super.visitHexColorTerm(node);
    }
  }
}
