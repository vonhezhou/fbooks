import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';

/// 保留原始十六进制色值的 CSS 打印器，供清理与受控级联共用。
class FlowCssPrinter extends css.CssPrinter {
  @override
  void visitMediaDirective(css.MediaDirective node) {
    if (node is FlowCssSupportsRule) {
      emit('@supports ${node.conditionText} {');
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
