import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_nth_formula.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';

bool flowCssNthFunction(css.SimpleSelector atom) =>
    atom is css.PseudoClassFunctionSelector &&
    flowCssNthNames.contains(flowCssAsciiLowercase(atom.name));

class FlowCssNthSelector {
  const FlowCssNthSelector(
    this.name,
    this.formula,
    this.end,
    this.argumentLength,
  );
  final String name;
  final FlowCssNthFormula formula;
  final int end;
  final int argumentLength;
  String get cssText => ':$name(${formula.css})';
}

/// csslib 的函数 span 仅覆盖函数头，参数 AST 可能丢前缀；从父选择器完整源码读取。
FlowCssNthSelector? parseFlowCssNthSelector(
  css.Selector selector,
  css.SimpleSelector atom,
) {
  if (!flowCssNthFunction(atom)) return null;
  final span = selector.span;
  final prefix = atom.span;
  final source = flowCssSelectorSource(selector);
  if (span == null ||
      prefix == null ||
      source == null ||
      source.length > 65536) {
    return null;
  }
  final name = flowCssAsciiLowercase(atom.name);
  if (flowCssAsciiLowercase(prefix.text) != ':$name(') return null;
  final start = prefix.start.offset - span.start.offset;
  final bounds = flowCssNthArgument(source, start);
  if (bounds == null || bounds.name != name) return null;
  final argument = source.substring(bounds.start, bounds.end);
  final formula = parseFlowCssNthFormula(argument);
  if (formula == null) return null;
  return FlowCssNthSelector(name, formula, bounds.end + 1, argument.length);
}
