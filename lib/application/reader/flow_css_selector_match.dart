import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:html/dom.dart' as dom;

const _attributeOperators = {'~=', '^=', r'$=', '*='};
const _controlledPseudos = {
  'root',
  'empty',
  'first-of-type',
  'last-of-type',
  'only-of-type',
};
final _cssSpace = RegExp(r'[ \t\r\n\f]+');

class _MatchLimit implements Exception {}

class _MatchBudget {
  var remaining = 1048576;
  void use([int work = 1]) {
    remaining -= work;
    if (remaining < 0) throw _MatchLimit();
  }
}

/// 只替换依赖匹配器未完整实现的属性／结构伪类语义，其余路径保持原匹配。
/// 工作预算按单个选择器计算；耗尽时整条忽略，不产生部分级联。
List<dom.Element> flowCssQuerySelectorAll(
  dom.Document document,
  css.Selector original,
  String source,
) {
  final atoms = original.simpleSelectorSequences.map((s) => s.simpleSelector);
  final controlled = atoms.any(
    (a) =>
        a is css.AttributeSelector &&
            _attributeOperators.contains(a.matchOperator()) ||
        a is css.PseudoClassSelector &&
            _controlledPseudos.contains(a.name.toLowerCase()),
  );
  if (!controlled || atoms.any((a) => a is css.NamespaceSelector)) {
    return document.querySelectorAll(source);
  }
  if (source.length > 65536 || original.simpleSelectorSequences.length > 4096) {
    return const [];
  }
  // 注释与大小写规范化可能修正组合符，使用同一规范源码重新解析。
  final errors = <css.Message>[];
  final group = css.parseSelectorGroup(source, errors: errors);
  if (errors.isNotEmpty || group == null || group.selectors.length != 1) {
    throw FormatException('Invalid controlled selector');
  }
  final sequences = group.selectors.single.simpleSelectorSequences;
  if (sequences.isEmpty || !sequences.first.isCombinatorNone) return const [];
  final compounds = <List<css.SimpleSelectorSequence>>[];
  for (final sequence in sequences) {
    if (compounds.isEmpty || !sequence.isCombinatorNone) compounds.add([]);
    compounds.last.add(sequence);
  }
  final budget = _MatchBudget();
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
      if (_matches(element, compounds, budget)) result.add(element);
      pending.addAll(element.children.reversed);
    }
  } on _MatchLimit {
    return const [];
  }
  return result;
}

bool _matches(
  dom.Element element,
  List<List<css.SimpleSelectorSequence>> compounds,
  _MatchBudget budget,
) {
  var candidates = {element};
  for (var index = compounds.length - 1; index >= 0; index--) {
    final compound = compounds[index];
    final next = <dom.Element>{};
    for (final candidate in candidates) {
      budget.use();
      if (!compound.every((s) {
        budget.use();
        return _atomMatches(candidate, s.simpleSelector, budget);
      })) {
        continue;
      }
      if (index == 0) return true;
      for (final related in _related(candidate, compound.first)) {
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
) sync* {
  if (sequence.isCombinatorGreater || sequence.isCombinatorDescendant) {
    var parent = element.parent;
    while (parent != null) {
      yield parent;
      if (sequence.isCombinatorGreater) break;
      parent = parent.parent;
    }
  } else if (sequence.isCombinatorPlus || sequence.isCombinatorTilde) {
    var sibling = element.previousElementSibling;
    while (sibling != null) {
      yield sibling;
      if (sequence.isCombinatorPlus) break;
      sibling = sibling.previousElementSibling;
    }
  }
}

bool _atomMatches(
  dom.Element element,
  css.SimpleSelector atom,
  _MatchBudget budget,
) {
  if (atom is css.AttributeSelector) {
    final value = element.attributes[atom.name.toLowerCase()];
    if (value == null) return false;
    final operand = '${atom.value}';
    budget.use(value.length + operand.length);
    return switch (atom.matchOperator()) {
      '' => true,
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
  if (atom is css.IdSelector) {
    budget.use(element.id.length + atom.name.length);
    return element.id == atom.name;
  }
  if (atom is css.ClassSelector) {
    budget.use((element.attributes['class']?.length ?? 0) + atom.name.length);
    return element.classes.contains(atom.name);
  }
  if (atom is css.ElementSelector) {
    return !atom.isThis &&
        (atom.isWildcard || element.localName == atom.name.toLowerCase());
  }
  if (atom is css.PseudoClassSelector) {
    return switch (atom.name.toLowerCase()) {
      'root' => _root(element, budget),
      'empty' => _empty(element, budget),
      'first-of-type' => !_hasTypeSibling(element, budget, previous: true),
      'last-of-type' => !_hasTypeSibling(element, budget, previous: false),
      'only-of-type' =>
        !_hasTypeSibling(element, budget, previous: true) &&
            !_hasTypeSibling(element, budget, previous: false),
      'first-child' => element.previousElementSibling == null,
      'last-child' => element.nextElementSibling == null,
      'only-child' =>
        element.previousElementSibling == null &&
            element.nextElementSibling == null,
      _ => false,
    };
  }
  return false;
}

bool _root(dom.Element element, _MatchBudget budget) {
  final parent = element.parentNode;
  if (parent is! dom.Document) return false;
  for (final node in parent.nodes) {
    budget.use();
    if (node is dom.Element) return identical(node, element);
  }
  return false;
}

bool _empty(dom.Element element, _MatchBudget budget) {
  for (final node in element.nodes) {
    budget.use();
    if (node is dom.Element || node is dom.Text && node.text.isNotEmpty) {
      return false;
    }
  }
  return true;
}

bool _hasTypeSibling(
  dom.Element element,
  _MatchBudget budget, {
  required bool previous,
}) {
  var sibling = previous
      ? element.previousElementSibling
      : element.nextElementSibling;
  while (sibling != null) {
    budget.use(
      1 +
          (sibling.localName?.length ?? 0) +
          (element.localName?.length ?? 0) +
          (sibling.namespaceUri?.length ?? 0) +
          (element.namespaceUri?.length ?? 0),
    );
    if (sibling.localName == element.localName &&
        sibling.namespaceUri == element.namespaceUri) {
      return true;
    }
    sibling = previous
        ? sibling.previousElementSibling
        : sibling.nextElementSibling;
  }
  return false;
}
