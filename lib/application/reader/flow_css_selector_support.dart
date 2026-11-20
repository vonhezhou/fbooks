import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_identifier_selector.dart';
import 'package:fbooks/application/reader/flow_css_namespace_selector.dart';
import 'package:fbooks/application/reader/flow_css_nth_selector.dart';
import 'package:fbooks/application/reader/flow_css_negation_selector.dart';
import 'package:fbooks/application/reader/flow_css_choice_selector.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';
import 'package:fbooks/application/reader/flow_css_attribute_selector.dart';
import 'package:fbooks/application/reader/flow_css_attribute_value.dart';

bool flowCssStructuralPseudo(
  css.SimpleSelector part, {
  css.Selector? selector,
}) {
  if (selector != null && parseFlowCssNthSelector(selector, part) != null) {
    return true;
  }
  if (part is! css.PseudoClassSelector ||
      part is css.PseudoClassFunctionSelector) {
    return false;
  }
  final name = selector == null
      ? part.name
      : flowCssIdentifierSelector(selector, part)?.value;
  return name != null &&
      const {
        'any-link',
        'link',
        'visited',
        'first-child',
        'last-child',
        'only-child',
        'root',
        'scope',
        'empty',
        'first-of-type',
        'last-of-type',
        'only-of-type',
      }.contains(flowCssAsciiLowercase(name));
}

/// 属性字符串中的冒号是值，伪类只接受实际匹配器支持的条件。
bool _partAllowed(css.SimpleSelector part, css.Selector selector) {
  if ((part is css.IdSelector ||
          part is css.ClassSelector ||
          part is css.ElementSelector && !part.isWildcard) &&
      flowCssIdentifierSelector(selector, part) == null) {
    return false;
  }
  if (part is css.AttributeSelector &&
      flowCssAttributeSelectorValue(selector, part) == null) {
    return false;
  }
  if (part is! css.ElementSelector &&
      part is! css.IdSelector &&
      part is! css.ClassSelector &&
      part is! css.AttributeSelector &&
      part is! css.NamespaceSelector &&
      !flowCssStructuralPseudo(part, selector: selector) &&
      !flowCssNegationSupported(part, selector) &&
      flowCssSelectorChoices(selector, part) == null) {
    return false;
  }
  if (part is css.NamespaceSelector &&
      flowCssNamespaceSelector(selector, part) == null) {
    return false;
  }
  final text = part.span?.text;
  final negation = flowCssNegationSupported(part, selector);
  final choice = flowCssSelectorChoices(selector, part) != null;
  final structural = flowCssStructuralPseudo(part, selector: selector);
  return text != null &&
      (!text.contains(r'\') ||
          part is css.NamespaceSelector ||
          negation ||
          choice ||
          structural) &&
      (part is css.AttributeSelector ||
          part is css.NamespaceSelector ||
          structural ||
          negation ||
          choice ||
          !text.contains(':'));
}

/// 参数列表非 forgiving；每个复合条件都须完整受控，未知部分不能经取反激活。
bool flowCssNegationSupported(css.SimpleSelector part, css.Selector selector) {
  final negation = parseFlowCssNegationSelector(selector, part);
  return negation != null && flowCssSelectorGroupTexts(negation.group) != null;
}

/// 普通匹配可丢弃坏成员；能力查询保留完整支持标记，不能据此宣称所有成员可用。
FlowCssSelectorChoices? flowCssSelectorChoices(
  css.Selector owner,
  css.SimpleSelector atom,
) {
  final arguments = parseFlowCssChoiceArguments(owner, atom);
  if (arguments == null || _namespaceSyntax(flowCssSelectorSource(owner)!)) {
    return null;
  }
  final members = <({css.Selector selector, String text})>[];
  var fullySupported = arguments.members.isNotEmpty;
  for (final group in arguments.members) {
    final texts = group == null ? null : flowCssSelectorGroupTexts(group);
    if (texts == null || texts.length != 1) {
      fullySupported = false;
      continue;
    }
    members.add((selector: group!.selectors.single, text: texts.single));
  }
  return FlowCssSelectorChoices(
    arguments.name,
    members,
    arguments.atomCount,
    fullySupported,
    arguments.end,
  );
}

/// 不从字符串值或注释中计入 ID／类／类型选择器。
List<int> flowCssSelectorSpecificity(css.Selector selector) {
  var ids = 0, classes = 0, types = 0;
  for (final sequence in selector.simpleSelectorSequences) {
    final part = sequence.simpleSelector;
    final choices = flowCssSelectorChoices(selector, part);
    if (choices != null) {
      if (choices.name == 'is') {
        final maximum = _maximumSpecificity(
          choices.members.map((member) => member.selector),
        );
        ids += maximum[1];
        classes += maximum[2];
        types += maximum[3];
      }
      continue;
    }
    if (part is css.NegationSelector) {
      final negation = parseFlowCssNegationSelector(selector, part);
      if (negation == null) {
        continue;
      }
      final maximum = _maximumSpecificity(negation.group.selectors);
      ids += maximum[1];
      classes += maximum[2];
      types += maximum[3];
      continue;
    }
    final simple = part;
    if (simple is css.IdSelector) {
      ids++;
    } else if (simple is css.ClassSelector ||
        simple is css.AttributeSelector ||
        flowCssStructuralPseudo(simple, selector: selector)) {
      classes++;
    } else if (simple is css.ElementSelector && !simple.isWildcard ||
        simple is css.NamespaceSelector &&
            simple.nameAsSimpleSelector?.isWildcard != true) {
      types++;
    }
  }
  return [0, ids, classes, types];
}

List<int> _maximumSpecificity(Iterable<css.Selector> selectors) {
  var maximum = const [0, 0, 0, 0];
  for (final selector in selectors) {
    final weight = flowCssSelectorSpecificity(selector);
    if (weight[1] > maximum[1] ||
        weight[1] == maximum[1] &&
            (weight[2] > maximum[2] ||
                weight[2] == maximum[2] && weight[3] > maximum[3])) {
      maximum = weight;
    }
  }
  return maximum;
}

String? _gap(String source) {
  final result = StringBuffer();
  for (var index = 0; index < source.length; index++) {
    if (source.startsWith('/*', index)) {
      final end = source.indexOf('*/', index + 2);
      if (end < 0) return null;
      index = end + 1;
    } else {
      result.write(source[index]);
    }
  }
  return result.toString();
}

final _selectorWhitespace = RegExp(r'^[ \t\r\n\f]*$');
final _selectorCombinator = RegExp(r'^[ \t\r\n\f]*[>+~][ \t\r\n\f]*$');
final _selectorComma = RegExp(r'^[ \t\r\n\f]*,[ \t\r\n\f]*$');

/// 普通选择器列表非 forgiving；任一成员不受控或原始分隔不完整则整组不生效。
List<String>? flowCssSelectorGroupTexts(css.SelectorGroup group) {
  final span = group.span;
  if (span == null || group.selectors.isEmpty) {
    return null;
  }
  final source = span.text;
  final result = <String>[];
  var previous = 0;
  for (final selector in group.selectors) {
    final part = selector.span;
    if (part == null) {
      return null;
    }
    final start = part.start.offset - span.start.offset;
    final end = part.end.offset - span.start.offset;
    if (start < previous || end < start || end > source.length) {
      return null;
    }
    final gap = _gap(source.substring(previous, start));
    if (gap == null ||
        !(result.isEmpty ? _selectorWhitespace : _selectorComma).hasMatch(
          gap,
        )) {
      return null;
    }
    final text = flowCssSelectorText(selector);
    if (text == null) {
      return null;
    }
    result.add(text);
    previous = end;
  }
  final tail = _gap(source.substring(previous));
  return tail != null && _selectorWhitespace.hasMatch(tail) ? result : null;
}

bool _uncommentedShape(css.Selector selector) {
  var started = false;
  final sequences = selector.simpleSelectorSequences;
  if (sequences.isEmpty || !sequences.first.isCombinatorNone) return false;
  final span = selector.span;
  final source = flowCssSelectorSource(selector);
  if (span == null || source == null) return false;
  var previous = 0;
  for (final sequence in sequences) {
    final simple = sequence.simpleSelector;
    final part = simple.span;
    if (part == null) return false;
    final start = part.start.offset - span.start.offset;
    final end = part.end.offset - span.start.offset;
    if (start < previous || end < start || end > source.length) return false;
    final gap = source.substring(previous, start);
    if (!started) {
      if (!_selectorWhitespace.hasMatch(gap)) return false;
    } else if (gap.isNotEmpty) {
      if (!_selectorWhitespace.hasMatch(gap) &&
          !_selectorCombinator.hasMatch(gap)) {
        return false;
      }
      started = false;
    }
    if (started &&
        (simple is css.ElementSelector || simple is css.NamespaceSelector)) {
      return false;
    }
    started = true;
    previous = end;
  }
  return _selectorWhitespace.hasMatch(source.substring(previous));
}

/// 校验复合选择器结构并重建注释间隙，不合并词法单元或改写属性值。
String? flowCssSelectorText(css.Selector selector) {
  final span = selector.span;
  if (span == null) return null;
  final source = flowCssSelectorSource(selector)!;
  if (!source.contains('/*') &&
      !selector.simpleSelectorSequences.any(
        (sequence) =>
            sequence.simpleSelector is css.PseudoClassFunctionSelector ||
            flowCssStructuralPseudo(
              sequence.simpleSelector,
              selector: selector,
            ),
      )) {
    return _uncommentedShape(selector) &&
            selector.simpleSelectorSequences.every(
              (sequence) => _partAllowed(sequence.simpleSelector, selector),
            )
        ? source
        : null;
  }
  final sequences = selector.simpleSelectorSequences;
  if (source.length > 65536 || sequences.length > 4096) return null;
  final result = StringBuffer();
  var previous = 0;
  var compoundStarted = false;
  for (final sequence in sequences) {
    final simple = sequence.simpleSelector;
    final part = simple.span;
    final choices = flowCssSelectorChoices(selector, simple);
    if (part == null ||
        part.text.contains('/*') &&
            simple is! css.NegationSelector &&
            simple is! css.NamespaceSelector &&
            choices == null &&
            !flowCssStructuralPseudo(simple, selector: selector) ||
        !_partAllowed(simple, selector) ||
        simple is! css.ElementSelector &&
            simple is! css.IdSelector &&
            simple is! css.ClassSelector &&
            simple is! css.AttributeSelector &&
            simple is! css.NamespaceSelector &&
            !flowCssStructuralPseudo(simple, selector: selector) &&
            !flowCssNegationSupported(simple, selector) &&
            choices == null) {
      return null;
    }
    final start = part.start.offset - span.start.offset;
    final nth = parseFlowCssNthSelector(selector, simple);
    final end = choices?.end ?? nth?.end ?? part.end.offset - span.start.offset;
    if (start < previous || end < start || end > source.length) return null;
    final gap = _gap(source.substring(previous, start));
    if (gap == null) return null;
    final trimmed = gap.trim();
    final String combinator;
    if (trimmed.isEmpty) {
      combinator = gap.isEmpty ? '' : ' ';
    } else if (const {'>', '+', '~'}.contains(trimmed) && compoundStarted) {
      combinator = ' $trimmed ';
    } else {
      return null;
    }
    if (combinator.isNotEmpty) compoundStarted = false;
    if (simple.isThis ||
        simple is! css.NamespaceSelector &&
            !simple.isWildcard &&
            parseFlowCssIdentifier(simple.name) == null ||
        (simple is css.ElementSelector || simple is css.NamespaceSelector) &&
            compoundStarted) {
      return null;
    }
    final text =
        nth?.cssText ??
        (flowCssStructuralPseudo(simple, selector: selector)
            ? ':${flowCssAsciiLowercase(flowCssIdentifierSelector(selector, simple)!.value)}'
            : simple is css.AttributeSelector
            ? flowCssAttributeSelectorText(selector, simple)!
            : simple is css.IdSelector ||
                  simple is css.ClassSelector ||
                  simple is css.ElementSelector && !simple.isWildcard
            ? flowCssIdentifierSelector(selector, simple)!.source
            : simple is css.NegationSelector || choices != null
            ? source.substring(start, end)
            : simple is css.NamespaceSelector
            ? flowCssNamespaceSelector(selector, simple)!.source
            : part.text);
    result.write('$combinator$text');
    compoundStarted = true;
    previous = end;
  }
  final tail = _gap(source.substring(previous));
  return tail?.trim().isEmpty == true ? result.toString() : null;
}

bool _namespaceSyntax(String source) {
  var insideAttribute = false;
  for (var index = 0; index < source.length; index++) {
    final char = source[index];
    if (source.startsWith('/*', index)) {
      final end = source.indexOf('*/', index + 2);
      if (end < 0) return false;
      index = end + 1;
    } else if (char == '[') {
      final attribute = parseFlowCssAttributeValue(source, index);
      if (attribute != null) {
        index = attribute.end - 1;
      } else {
        // 损坏或命名空间属性不能借用类型选择器的通配前缀路径。
        // 完整有效属性已由上面的字段词法器跳过。
        insideAttribute = true;
      }
    } else if (char == '"' || char == "'") {
      for (index++; index < source.length; index++) {
        if (source[index] == r'\') {
          index++;
        } else if (source[index] == char) {
          break;
        }
      }
    } else if (char == ']') {
      insideAttribute = false;
    } else if (!insideAttribute &&
        consumeFlowCssNamespaceType(source, index) != null) {
      final token = consumeFlowCssNamespaceType(source, index)!;
      index = token.end - 1;
    } else if (consumeFlowCssIdentifier(source, index) case final token?) {
      if (source.startsWith('|', token.end) &&
          !source.startsWith('||', token.end) &&
          !source.startsWith('|=', token.end)) {
        return true;
      }
      index = token.end - 1;
    } else if (char == r'\') {
      final token = consumeFlowCssIdentifier(source, index);
      index = token == null ? index + 1 : token.end - 1;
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
  source = normalizeFlowCssNulls(source);
  if (_namespaceSyntax(source)) return null;
  try {
    final errors = <css.Message>[];
    final group = parseFlowCssSelectorGroup(source, errors: errors);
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
    var atomCount = selector.simpleSelectorSequences.length;
    var fullySupported = true;
    for (final sequence in selector.simpleSelectorSequences) {
      atomCount +=
          parseFlowCssNegationSelector(
            selector,
            sequence.simpleSelector,
          )?.atomCount ??
          0;
      final choices = flowCssSelectorChoices(selector, sequence.simpleSelector);
      atomCount += choices?.atomCount ?? 0;
      if (choices != null && !choices.fullySupported) fullySupported = false;
    }
    if (atomCount > 256) return null;
    if (!fullySupported) return false;
    if (selector.simpleSelectorSequences.isEmpty) return false;
    if (!selector.simpleSelectorSequences.first.isCombinatorNone) return false;
    if (flowCssSelectorText(selector) == null) return false;
    for (final sequence in selector.simpleSelectorSequences) {
      if (!(sequence.isCombinatorNone ||
          sequence.isCombinatorDescendant ||
          sequence.isCombinatorGreater ||
          sequence.isCombinatorPlus ||
          sequence.isCombinatorTilde)) {
        return false;
      }
      final simple = sequence.simpleSelector;
      if (simple is! css.NamespaceSelector &&
          !simple.isWildcard &&
          parseFlowCssIdentifier(simple.name) == null) {
        return false;
      }
      if (simple is css.ElementSelector &&
          (simple.isThis || !simple.isWildcard && simple.name.isEmpty)) {
        return false;
      }
      if (simple is css.AttributeSelector) {
        if (!const {
          '',
          '=',
          '|=',
          '~=',
          '^=',
          r'$=',
          '*=',
        }.contains(simple.matchOperator())) {
          return false;
        }
      } else if (simple is! css.ElementSelector &&
          simple is! css.IdSelector &&
          simple is! css.ClassSelector &&
          simple is! css.NamespaceSelector &&
          !flowCssStructuralPseudo(simple, selector: selector) &&
          !flowCssNegationSupported(simple, selector) &&
          flowCssSelectorChoices(selector, simple) == null) {
        return false;
      }
    }
    return true;
  } catch (_) {
    return false;
  }
}
