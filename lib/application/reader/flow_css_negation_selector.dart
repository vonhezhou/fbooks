import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_nth_selector.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';

class FlowCssNegationSelector {
  const FlowCssNegationSelector(this.group, this.atomCount);
  final css.SelectorGroup group;
  final int atomCount;
}

/// 从完整恢复参数解析，不读取原生 not 的占位参数；仅接受非嵌套的复合条件列表。
FlowCssNegationSelector? parseFlowCssNegationSelector(
  css.Selector owner,
  css.SimpleSelector atom,
) {
  if (atom is! css.NegationSelector) {
    return null;
  }
  final source = flowCssSelectorSource(owner);
  final span = owner.span, part = atom.span;
  if (source == null || span == null || part == null || source.length > 65536) {
    return null;
  }
  final start = part.start.offset - span.start.offset;
  final bounds = flowCssFunctionArgument(source, start, names: const {'not'});
  if (bounds == null || bounds.end + 1 != part.end.offset - span.start.offset) {
    return null;
  }
  final argument = source.substring(bounds.start, bounds.end);
  final errors = <css.Message>[];
  css.SelectorGroup? group;
  try {
    group = parseFlowCssSelectorGroup(argument, errors: errors);
  } on TypeError {
    // csslib 对损坏的限定名可能触发空断言；整组拒绝，不产生取反匹配。
    return null;
  } on RangeError {
    return null;
  }
  final groupSpan = group?.span;
  if (errors.isNotEmpty ||
      group == null ||
      groupSpan == null ||
      group.selectors.isEmpty ||
      skipFlowCssSpace(argument, 0) != groupSpan.start.offset ||
      skipFlowCssSpace(argument, groupSpan.end.offset) != argument.length) {
    return null;
  }
  var count = 0;
  for (final selector in group.selectors) {
    final text = flowCssSelectorSource(selector);
    final selectorSpan = selector.span;
    if (text == null ||
        selectorSpan == null ||
        selector.simpleSelectorSequences.isEmpty) {
      return null;
    }
    var previous = 0;
    var first = true;
    for (final sequence in selector.simpleSelectorSequences) {
      final condition = sequence.simpleSelector;
      final conditionSpan = condition.span;
      if (condition is css.NegationSelector ||
          conditionSpan == null ||
          ++count > 4096) {
        return null;
      }
      final offset = conditionSpan.start.offset - selectorSpan.start.offset;
      if (offset < previous ||
          offset > text.length ||
          (first
                  ? skipFlowCssSpace(text, previous)
                  : skipFlowCssComments(text, previous)) !=
              offset) {
        return null;
      }
      previous =
          parseFlowCssNthSelector(selector, condition)?.end ??
          conditionSpan.end.offset - selectorSpan.start.offset;
      if (previous < offset || previous > text.length) {
        return null;
      }
      first = false;
    }
    if (skipFlowCssSpace(text, previous) != text.length) {
      return null;
    }
  }
  return FlowCssNegationSelector(group, count);
}
