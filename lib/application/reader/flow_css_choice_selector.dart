import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';

class FlowCssChoiceArguments {
  const FlowCssChoiceArguments(
    this.name,
    this.members,
    this.atomCount,
    this.end,
  );
  final String name;
  final List<css.SelectorGroup?> members;
  final int atomCount;
  final int end;
}

class FlowCssSelectorChoices {
  const FlowCssSelectorChoices(
    this.name,
    this.members,
    this.atomCount,
    this.fullySupported,
    this.end,
  );
  final String name;
  final List<({css.Selector selector, String text})> members;
  final int atomCount;
  final bool fullySupported;
  final int end;
}

List<String>? _members(String source) {
  final result = <String>[];
  var start = 0, parentheses = 0, brackets = 0;
  for (var index = 0; index < source.length; index++) {
    final char = source[index];
    if (source.startsWith('/*', index)) {
      final close = source.indexOf('*/', index + 2);
      if (close < 0) return null;
      index = close + 1;
    } else if (char == '"' || char == "'") {
      final end = consumeFlowCssStringEnd(source, index, limit: source.length);
      if (end == null) return null;
      index = end - 1;
    } else if (char == r'\') {
      index++;
    } else if (char == '(') {
      parentheses++;
    } else if (char == ')') {
      parentheses--;
    } else if (char == '[') {
      brackets++;
    } else if (char == ']') {
      brackets--;
    } else if (char == ',' && parentheses == 0 && brackets == 0) {
      result.add(source.substring(start, index));
      if (result.length >= 4096) return null;
      start = index + 1;
    }
  }
  result.add(source.substring(start));
  return result;
}

/// 恢复完整非嵌套参数；坏成员留作失败项，不能在能力查询中被静默丢弃。
FlowCssChoiceArguments? parseFlowCssChoiceArguments(
  css.Selector owner,
  css.SimpleSelector atom,
) {
  if (atom is! css.PseudoClassFunctionSelector) return null;
  final source = flowCssSelectorSource(owner);
  final span = owner.span, part = atom.span;
  if (source == null || span == null || part == null || source.length > 65536) {
    return null;
  }
  final start = part.start.offset - span.start.offset;
  final bounds = flowCssFunctionArgument(
    source,
    start,
    names: const {'is', 'where'},
  );
  if (bounds == null) return null;
  final texts = _members(source.substring(bounds.start, bounds.end));
  if (texts == null) return null;
  final members = <css.SelectorGroup?>[];
  var count = 0;
  for (final text in texts) {
    final errors = <css.Message>[];
    css.SelectorGroup? group;
    try {
      group = parseFlowCssSelectorGroup(text, errors: errors);
    } on TypeError {
      group = null;
    } on RangeError {
      group = null;
    }
    final groupSpan = group?.span;
    var atoms = 0;
    if (group != null) {
      for (final selector in group.selectors) {
        for (final sequence in selector.simpleSelectorSequences) {
          atoms++;
          final member = sequence.simpleSelector;
          if (member is css.NegationSelector) return null;
          if (member is css.PseudoClassFunctionSelector &&
              member.span != null &&
              selector.span != null) {
            final nested = flowCssFunctionArgument(
              flowCssSelectorSource(selector)!,
              member.span!.start.offset - selector.span!.start.offset,
              names: const {'not', 'is', 'where'},
            );
            if (nested != null) return null;
          }
        }
      }
    }
    count += atoms == 0 ? 1 : atoms;
    if (count > 4096) return null;
    if (errors.isNotEmpty ||
        group == null ||
        groupSpan == null ||
        group.selectors.length != 1 ||
        skipFlowCssSpace(text, 0) != groupSpan.start.offset ||
        skipFlowCssSpace(text, groupSpan.end.offset) != text.length) {
      members.add(null);
    } else {
      members.add(group);
    }
  }
  return FlowCssChoiceArguments(bounds.name, members, count, bounds.end + 1);
}
