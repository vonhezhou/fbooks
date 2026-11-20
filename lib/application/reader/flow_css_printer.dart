import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_image_value.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';
import 'package:fbooks/application/reader/flow_css_numeric_terms.dart';

/// 保留原始十六进制色值的 CSS 打印器，供清理与受控级联共用。
class FlowCssPrinter extends css.CssPrinter {
  @override
  void visitExpressions(css.Expressions node) {
    final restored = restoreFlowCssNumericTerms(node);
    if (restored == null) {
      super.visitExpressions(node);
      return;
    }
    super.visitExpressions(
      css.Expressions(node.span)..expressions.addAll(restored),
    );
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
