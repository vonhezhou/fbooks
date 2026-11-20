import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:html/dom.dart' as dom;
import 'package:fbooks/application/reader/flow_css_nth_selector.dart';
import 'package:fbooks/application/reader/flow_css_negation_selector.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';
import 'package:fbooks/application/reader/flow_css_attribute_case.dart';
import 'package:fbooks/application/reader/flow_css_attribute_selector.dart';
import 'package:fbooks/application/reader/flow_css_attribute_value.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:fbooks/application/reader/flow_css_identifier_selector.dart';
import 'package:fbooks/application/reader/flow_css_namespace_selector.dart';

final _cssSpace = RegExp(r'[ \t\r\n\f]+');

class _MatchLimit implements Exception {}

typedef _CompiledSelector = List<List<css.SimpleSelectorSequence>>;

typedef _SiblingPosition = ({
  int forward,
  int reverse,
  int typedForward,
  int typedReverse,
});

class _SelectorMatchContext {
  _SelectorMatchContext(
    this.attributes,
    this.names,
    this.negations,
    this.choices,
  );
  final Map<css.SimpleSelector, List<_CompiledSelector>> negations;
  final Map<css.SimpleSelector, List<_CompiledSelector>> choices;
  final Map<css.SimpleSelector, FlowCssAttributeValue> attributes;
  final Map<css.SimpleSelector, String> names;
  var remaining = 1048576;
  final _parents = <dom.Node>{};
  final _children = <dom.Node, List<dom.Element>>{};
  final _positions = <dom.Element, _SiblingPosition>{};
  void use([int work = 1]) {
    remaining -= work;
    if (remaining < 0) throw _MatchLimit();
  }

  _SiblingPosition position(dom.Element element) {
    final parent = element.parentNode;
    if (parent == null) {
      return (forward: 1, reverse: 1, typedForward: 1, typedReverse: 1);
    }
    if (_parents.add(parent)) {
      final children = <dom.Element>[];
      final totals = <(String?, String?), int>{};
      final typedIndices = <dom.Element, int>{};
      for (final node in parent.nodes) {
        use(
          1 +
              (node is dom.Element
                  ? (node.localName?.length ?? 0) +
                        (node.namespaceUri?.length ?? 0)
                  : 0),
        );
        if (node is! dom.Element) continue;
        children.add(node);
        final key = (node.namespaceUri, node.localName);
        typedIndices[node] = totals.update(
          key,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
      for (var index = 0; index < children.length; index++) {
        use();
        final child = children[index];
        final typed = typedIndices[child]!;
        _positions[child] = (
          forward: index + 1,
          reverse: children.length - index,
          typedForward: typed,
          typedReverse:
              totals[(child.namespaceUri, child.localName)]! - typed + 1,
        );
      }
      _children[parent] = children;
    }
    return _positions[element]!;
  }

  dom.Element? previousSibling(dom.Element element) {
    final parent = element.parentNode;
    if (parent == null) return null;
    final index = position(element).forward - 2;
    final children = _children[parent]!;
    use();
    return index >= 0 && index < children.length ? children[index] : null;
  }
}

/// 已支持的选择器共用类型／类／属性语义，不按转义与操作符切换匹配器。
/// 工作预算按单个选择器计算；耗尽时整条忽略，不产生部分级联。
List<dom.Element> flowCssQuerySelectorAll(
  dom.Document document,
  css.Selector original,
  String source,
) {
  if (source.length > 65536 || original.simpleSelectorSequences.length > 4096) {
    return const [];
  }
  // 注释与大小写规范化可能修正组合符，使用同一规范源码重新解析。
  final errors = <css.Message>[];
  final group = parseFlowCssSelectorGroup(source, errors: errors);
  if (errors.isNotEmpty || group == null || group.selectors.length != 1) {
    throw FormatException('Invalid controlled selector');
  }
  final selector = group.selectors.single;
  final sequences = selector.simpleSelectorSequences;
  if (sequences.isEmpty || !sequences.first.isCombinatorNone) return const [];
  final compounds = _compileRelations(selector);
  if (compounds == null) {
    return const [];
  }
  final nths = <css.SimpleSelector, FlowCssNthSelector>{};
  final attributes = <css.SimpleSelector, FlowCssAttributeValue>{};
  final names = <css.SimpleSelector, String>{};
  final negations = <css.SimpleSelector, List<_CompiledSelector>>{};
  final choices = <css.SimpleSelector, List<_CompiledSelector>>{};
  var atomCount = sequences.length;
  for (final sequence in sequences) {
    final atom = sequence.simpleSelector;
    if (atom is css.NegationSelector &&
        !flowCssNegationSupported(atom, selector)) {
      return const [];
    }
    final conditions = <(css.SimpleSelector, css.Selector)>[];
    final choice = flowCssSelectorChoices(selector, atom);
    if (atom is css.NegationSelector || choice != null) {
      final argument = atom is css.NegationSelector
          ? parseFlowCssNegationSelector(selector, atom)!
          : null;
      atomCount += argument?.atomCount ?? choice!.atomCount;
      if (atomCount > 4096) {
        return const [];
      }
      final compiled = <_CompiledSelector>[];
      final texts = argument == null
          ? choice!.members.map((member) => member.text)
          : flowCssSelectorGroupTexts(argument.group)!;
      for (final text in texts) {
        final errors = <css.Message>[];
        final group = parseFlowCssSelectorGroup(text, errors: errors);
        if (errors.isNotEmpty || group == null || group.selectors.length != 1) {
          return const [];
        }
        final member = group.selectors.single;
        final relations = _compileRelations(member);
        if (relations == null) {
          return const [];
        }
        compiled.add(relations);
        conditions.addAll([
          for (final part in member.simpleSelectorSequences)
            (part.simpleSelector, member),
        ]);
      }
      if (argument != null) {
        negations[atom] = compiled;
      } else {
        choices[atom] = compiled;
      }
    } else {
      conditions.add((atom, selector));
    }
    for (final (condition, owner) in conditions) {
      if (condition is css.NamespaceSelector) {
        final type = flowCssNamespaceSelector(owner, condition);
        if (type == null) {
          return const [];
        }
        if (type.name != null) {
          names[condition] = type.name!;
        }
      }
      if (condition is css.IdSelector ||
          condition is css.ClassSelector ||
          condition is css.ElementSelector && !condition.isWildcard ||
          condition is css.PseudoClassSelector &&
              condition is! css.PseudoClassFunctionSelector) {
        final name = flowCssIdentifierSelector(owner, condition);
        if (name == null) {
          return const [];
        }
        names[condition] = name.value;
      }
      final token = flowCssAttributeSelectorValue(owner, condition);
      if (condition is css.AttributeSelector) {
        if (token == null) {
          return const [];
        }
        attributes[condition] = token;
      }
      final nth = parseFlowCssNthSelector(owner, condition);
      if (nth != null) {
        nths[condition] = nth;
      }
    }
  }
  final budget = _SelectorMatchContext(attributes, names, negations, choices);
  final result = <dom.Element>[];
  final pending = document.nodes
      .whereType<dom.Element>()
      .toList()
      .reversed
      .toList();
  try {
    while (pending.isNotEmpty) {
      budget.use();
      final element = pending.removeLast();
      if (_matches(element, compounds, budget, nths)) result.add(element);
      pending.addAll(element.children.reversed);
    }
  } on _MatchLimit {
    return const [];
  }
  return result;
}

/// 外层和逻辑参数共用关系编译；参数先经源码规范化，注释不改变关系身份。
_CompiledSelector? _compileRelations(css.Selector selector) {
  final sequences = selector.simpleSelectorSequences;
  if (sequences.isEmpty || !sequences.first.isCombinatorNone) {
    return null;
  }
  final result = <List<css.SimpleSelectorSequence>>[];
  for (final sequence in sequences) {
    if (!(sequence.isCombinatorNone ||
        sequence.isCombinatorDescendant ||
        sequence.isCombinatorGreater ||
        sequence.isCombinatorPlus ||
        sequence.isCombinatorTilde)) {
      return null;
    }
    if (result.isEmpty || !sequence.isCombinatorNone) {
      result.add([]);
    }
    result.last.add(sequence);
  }
  return result;
}

bool _matches(
  dom.Element element,
  _CompiledSelector compounds,
  _SelectorMatchContext budget,
  Map<css.SimpleSelector, FlowCssNthSelector> nths,
) {
  var candidates = {element};
  for (var index = compounds.length - 1; index >= 0; index--) {
    final compound = compounds[index];
    final next = <dom.Element>{};
    for (final candidate in candidates) {
      budget.use();
      if (!compound.every((s) {
        budget.use();
        return _atomMatches(candidate, s.simpleSelector, budget, nths);
      })) {
        continue;
      }
      if (index == 0) return true;
      for (final related in _related(candidate, compound.first, budget)) {
        budget.use();
        next.add(related);
      }
    }
    if (next.isEmpty) return false;
    candidates = next;
  }
  return false;
}

Iterable<dom.Element> _related(
  dom.Element element,
  css.SimpleSelectorSequence sequence,
  _SelectorMatchContext budget,
) sync* {
  if (sequence.isCombinatorGreater || sequence.isCombinatorDescendant) {
    var parent = element.parent;
    while (parent != null) {
      yield parent;
      if (sequence.isCombinatorGreater) break;
      parent = parent.parent;
    }
  } else if (sequence.isCombinatorPlus || sequence.isCombinatorTilde) {
    var sibling = budget.previousSibling(element);
    while (sibling != null) {
      yield sibling;
      if (sequence.isCombinatorPlus) break;
      sibling = budget.previousSibling(sibling);
    }
  }
}

bool _attributeValueMatches(
  String value,
  FlowCssAttributeValue attribute,
  _SelectorMatchContext budget, {
  required bool insensitiveByDefault,
}) {
  if (attribute.operator.isEmpty) {
    return true;
  }
  var operand = attribute.value ?? '';
  final insensitive =
      attribute.flag == 'i' || attribute.flag == null && insensitiveByDefault;
  budget.use((value.length + operand.length) * (insensitive ? 2 : 1));
  if (insensitive) {
    value = flowCssAsciiLowercase(value);
    operand = flowCssAsciiLowercase(operand);
  }
  return switch (attribute.operator) {
    '=' => value == operand,
    '|=' => value == operand || value.startsWith('$operand-'),
    '~=' =>
      operand.isNotEmpty &&
          !_cssSpace.hasMatch(operand) &&
          value.split(_cssSpace).contains(operand),
    '^=' => operand.isNotEmpty && value.startsWith(operand),
    r'$=' => operand.isNotEmpty && value.endsWith(operand),
    '*=' => operand.isNotEmpty && value.contains(operand),
    _ => false,
  };
}

bool _atomMatches(
  dom.Element element,
  css.SimpleSelector atom,
  _SelectorMatchContext budget,
  Map<css.SimpleSelector, FlowCssNthSelector> nths,
) {
  final choices = budget.choices[atom];
  if (choices != null) {
    budget.use();
    for (final selector in choices) {
      budget.use();
      if (_matches(element, selector, budget, nths)) return true;
    }
    return false;
  }
  if (atom is css.NegationSelector) {
    budget.use();
    for (final selector in budget.negations[atom]!) {
      budget.use();
      if (_matches(element, selector, budget, nths)) {
        return false;
      }
    }
    return true;
  }
  if (atom is css.AttributeSelector) {
    final attribute = budget.attributes[atom]!;
    budget.use(attribute.name.length);
    final html = element.namespaceUri == 'http://www.w3.org/1999/xhtml';
    final name = html ? flowCssAsciiLowercase(attribute.name) : attribute.name;
    final insensitiveByDefault =
        html && flowCssHtmlAttributeValueInsensitive(name);
    if (!attribute.anyNamespace) {
      final value = element.attributes[name];
      return value != null &&
          _attributeValueMatches(
            value,
            attribute,
            budget,
            insensitiveByDefault: insensitiveByDefault,
          );
    }
    for (final entry in element.attributes.entries) {
      final key = entry.key;
      final String localName;
      final String namespace;
      if (key is String) {
        localName = key;
        namespace = '';
      } else if (key is dom.AttributeName) {
        localName = key.name;
        namespace = key.namespace;
      } else {
        continue;
      }
      budget.use(1 + localName.length + name.length);
      if (localName == name &&
          _attributeValueMatches(
            entry.value,
            attribute,
            budget,
            insensitiveByDefault: insensitiveByDefault && namespace.isEmpty,
          )) {
        return true;
      }
    }
    return false;
  }
  if (atom is css.IdSelector) {
    final name = budget.names[atom]!;
    budget.use(element.id.length + name.length);
    return element.id == name;
  }
  if (atom is css.ClassSelector) {
    final name = budget.names[atom]!;
    final classes = element.attributes['class'] ?? '';
    budget.use(classes.length + name.length);
    return name.isNotEmpty &&
        !_cssSpace.hasMatch(name) &&
        classes.split(_cssSpace).contains(name);
  }
  if (atom is css.ElementSelector || atom is css.NamespaceSelector) {
    if (atom is css.ElementSelector && atom.isThis) {
      return false;
    }
    if (atom is css.NamespaceSelector &&
        atom.namespace.isEmpty &&
        element.namespaceUri?.isNotEmpty == true) {
      return false;
    }
    if (atom.isWildcard ||
        atom is css.NamespaceSelector && !budget.names.containsKey(atom)) {
      return true;
    }
    final name = budget.names[atom];
    final localName = element.localName;
    if (name == null || localName == null) {
      return false;
    }
    final html = element.namespaceUri == 'http://www.w3.org/1999/xhtml';
    budget.use((name.length + localName.length) * (html ? 2 : 1));
    return html ? localName == flowCssAsciiLowercase(name) : localName == name;
  }
  if (atom is css.PseudoClassFunctionSelector) {
    final nth = nths[atom];
    return nth != null && _nthMatches(element, nth, budget);
  }
  if (atom is css.PseudoClassSelector) {
    return switch (flowCssAsciiLowercase(budget.names[atom] ?? atom.name)) {
      'any-link' || 'link' => _hyperlink(element, budget),
      // 不收集访问历史，按 Selectors 允许的隐私策略将链接统一视为未访问。
      'visited' => false,
      // 当前只按整章 Document 求值，未引入局部作用域或虚拟根。
      'root' || 'scope' => _root(element, budget),
      'empty' => _empty(element, budget),
      'first-of-type' => budget.position(element).typedForward == 1,
      'last-of-type' => budget.position(element).typedReverse == 1,
      'only-of-type' =>
        budget.position(element).typedForward == 1 &&
            budget.position(element).typedReverse == 1,
      'first-child' => budget.position(element).forward == 1,
      'last-child' => budget.position(element).reverse == 1,
      'only-child' =>
        budget.position(element).forward == 1 &&
            budget.position(element).reverse == 1,
      _ => false,
    };
  }
  return false;
}

bool _hyperlink(dom.Element element, _SelectorMatchContext budget) {
  final namespace = element.namespaceUri;
  final name = element.localName;
  budget.use(1 + (namespace?.length ?? 0) + (name?.length ?? 0));
  if (namespace == 'http://www.w3.org/1999/xhtml') {
    return (name == 'a' || name == 'area') &&
        element.attributes.containsKey('href');
  }
  if (namespace == 'http://www.w3.org/1998/Math/MathML') {
    return element.attributes.containsKey('href');
  }
  if (namespace != 'http://www.w3.org/2000/svg' || name != 'a') {
    return false;
  }
  if (element.attributes.containsKey('href')) return true;
  for (final key in element.attributes.keys) {
    budget.use();
    if (key is dom.AttributeName &&
        key.namespace == 'http://www.w3.org/1999/xlink' &&
        key.name == 'href') {
      return true;
    }
  }
  return false;
}

bool _nthMatches(
  dom.Element element,
  FlowCssNthSelector nth,
  _SelectorMatchContext budget,
) {
  budget.use(nth.argumentLength + 1);
  final previous = !nth.name.contains('last');
  final typed = nth.name.endsWith('of-type');
  final position = budget.position(element);
  final index = typed
      ? (previous ? position.typedForward : position.typedReverse)
      : (previous ? position.forward : position.reverse);
  return nth.formula.matches(index);
}

bool _root(dom.Element element, _SelectorMatchContext budget) {
  final parent = element.parentNode;
  if (parent is! dom.Document) return false;
  for (final node in parent.nodes) {
    budget.use();
    if (node is dom.Element) return identical(node, element);
  }
  return false;
}

bool _empty(dom.Element element, _SelectorMatchContext budget) {
  for (final node in element.nodes) {
    budget.use();
    if (node is dom.Element || node is dom.Text && node.text.isNotEmpty) {
      return false;
    }
  }
  return true;
}
