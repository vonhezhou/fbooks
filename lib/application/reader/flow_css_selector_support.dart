import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';

/// 与现有 DOM 级联共用的源码边界；不扩大伪类和转义选择器范围。
bool flowCssSelectorTextAllowed(String text) =>
    !text.contains(RegExp(r'[:\\]'));

bool _namespaceSyntax(String source) {
  for (var index = 0; index < source.length; index++) {
    final char = source[index];
    if (source.startsWith('/*', index)) {
      final end = source.indexOf('*/', index + 2);
      if (end < 0) return false;
      index = end + 1;
    } else if (char == '"' || char == "'") {
      for (index++; index < source.length; index++) {
        if (source[index] == r'\') {
          index++;
        } else if (source[index] == char) {
          break;
        }
      }
    } else if (char == '|' &&
        !source.startsWith('|=', index) &&
        !source.startsWith('||', index) &&
        (index == 0 || source[index - 1] != '|')) {
      return true;
    }
  }
  return false;
}

/// 只评估已在 DOM 匹配器具备完整语义的单个 complex-selector。
/// null 表示预算或命名空间上下文未评估，不能经 not 激活规则。
bool? flowCssSupportsSelector(String source) {
  if (source.length > 4096) return null;
  if (_namespaceSyntax(source)) return null;
  if (!flowCssSelectorTextAllowed(source)) return false;
  // DOM 匹配器以源码跨度判断后代关系，注释可能被误算为间隔；查询暂不声明支持。
  if (source.contains('/*')) return false;
  try {
    final errors = <css.Message>[];
    final group = css.parseSelectorGroup(source, errors: errors);
    if (errors.isNotEmpty || group == null || group.selectors.length != 1) {
      return false;
    }
    final span = group.span;
    if (span == null ||
        skipFlowCssSpace(source, 0) != span.start.offset ||
        skipFlowCssSpace(source, span.end.offset) != source.length) {
      return false;
    }
    final selector = group.selectors.single;
    if (selector.simpleSelectorSequences.length > 256) return null;
    if (selector.simpleSelectorSequences.isEmpty) return false;
    if (!selector.simpleSelectorSequences.first.isCombinatorNone) return false;
    for (final sequence in selector.simpleSelectorSequences) {
      if (!(sequence.isCombinatorNone ||
          sequence.isCombinatorDescendant ||
          sequence.isCombinatorGreater ||
          sequence.isCombinatorPlus ||
          sequence.isCombinatorTilde)) {
        return false;
      }
      final simple = sequence.simpleSelector;
      if (!simple.isWildcard && parseFlowCssIdentifier(simple.name) == null) {
        return false;
      }
      if (simple is css.ElementSelector &&
          (simple.isThis || !simple.isWildcard && simple.name.isEmpty)) {
        return false;
      }
      if (simple is css.AttributeSelector) {
        if (simple.matchOperator() != '' && simple.matchOperator() != '=') {
          return false;
        }
      } else if (simple is! css.ElementSelector &&
          simple is! css.IdSelector &&
          simple is! css.ClassSelector) {
        return false;
      }
    }
    return true;
  } catch (_) {
    return false;
  }
}
